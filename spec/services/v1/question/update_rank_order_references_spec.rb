# frozen_string_literal: true

require 'rails_helper'

RSpec.describe V1::Question::Update, type: :service do
  include ActiveJob::TestHelper

  let_it_be(:researcher) { create(:user, :confirmed, :researcher) }
  let_it_be(:intervention) { create(:intervention, user_id: researcher.id) }

  let(:session) { create(:session, intervention_id: intervention.id) }
  let(:question_group) { create(:question_group, session: session) }
  let(:question) { create(:question_rank_order, question_group: question_group) }

  def params_for(hash)
    ActionController::Parameters.new(question: hash).require(:question).permit!
  end

  def front_reflections(items)
    named = items.select { |row| row.dig('variable', 'name').present? }

    named.flat_map do |row|
      (1..named.size).map do |rank|
        {
          'variable' => row.dig('variable', 'name'),
          'value' => rank.to_s,
          'payload' => "#{row['payload']} - #{rank}",
          'text' => [],
          'sha256' => [],
          'audio_urls' => []
        }
      end
    end
  end

  def host_with_reflection_block(target)
    host = create(:question_single, question_group: question_group)
    host.update_column(:narrator, {
                         'blocks' => [{
                           'type' => 'Reflection',
                           'question_id' => target.id,
                           'session_id' => session.id,
                           'question_group_id' => target.question_group_id,
                           'reflections' => front_reflections(target.body['data'])
                         }],
                         'settings' => { 'voice' => false, 'animation' => true, 'character' => 'peedy' }
                       })
    host
  end

  def reflections_of(host)
    host.reload.narrator['blocks'].first['reflections'].map { |r| [r['variable'], r['value'], r['payload']] }
  end

  def rows_of(target)
    target.body['data'].map(&:deep_dup)
  end

  describe 'item matching by id' do
    it 'queues no rename when one item is removed and another is added without an id' do
      rows = rows_of(question)
      rows.delete_at(1)
      rows << { 'payload' => 'Fresh air', 'variable' => { 'name' => 'rank_fresh' } }

      expect { described_class.call(question, params_for(body: { data: rows })) }
        .not_to have_enqueued_job(UpdateJobs::AdjustQuestionVariableReferences)
    end

    it 'queues a rename when a kept item is renamed alongside a row without an id' do
      rows = rows_of(question)
      rows[0]['variable']['name'] = 'rank_rest'
      rows.delete_at(1)
      rows << { 'payload' => 'Fresh air', 'variable' => { 'name' => 'rank_fresh' } }

      expect { described_class.call(question, params_for(body: { data: rows })) }
        .to have_enqueued_job(UpdateJobs::AdjustQuestionVariableReferences)
        .with(question.id, 'rank_sleep', 'rank_rest')
        .exactly(:once)
    end
  end

  describe 'reflection blocks' do
    it 'gives a new item one reflection per rank and never an empty value' do
      host = host_with_reflection_block(question)
      rows = rows_of(question)
      rows << { 'id' => SecureRandom.uuid, 'payload' => 'Study', 'variable' => { 'name' => 'rank_study' } }

      perform_enqueued_jobs { described_class.call(question, params_for(body: { data: rows })) }

      reflections = reflections_of(host)
      expect(reflections.map(&:second)).not_to include('')
      expect(reflections).to include(['rank_study', '1', 'Study - 1'], ['rank_study', '4', 'Study - 4'])
      expect(reflections.count { |variable, _value, _payload| variable == 'rank_study' }).to eq(4)
    end

    it 'gives every existing item a reflection for the rank the new item adds' do
      host = host_with_reflection_block(question)
      rows = rows_of(question)
      rows << { 'id' => SecureRandom.uuid, 'payload' => 'Study', 'variable' => { 'name' => 'rank_study' } }

      perform_enqueued_jobs { described_class.call(question, params_for(body: { data: rows })) }

      expect(reflections_of(host)).to include(['rank_sleep', '4', 'Sleep - 4'], ['rank_food', '4', 'Food - 4'])
    end

    it 'rewrites both the variable and the payload when an item changes both at once' do
      host = host_with_reflection_block(question)
      rows = rows_of(question)
      rows[0]['payload'] = 'Rest'
      rows[0]['variable']['name'] = 'rank_rest'

      perform_enqueued_jobs { described_class.call(question, params_for(body: { data: rows })) }

      reflections = reflections_of(host)
      expect(reflections).to include(['rank_rest', '1', 'Rest - 1'], ['rank_rest', '3', 'Rest - 3'])
      expect(reflections.map(&:third)).not_to include('Sleep - 1')
    end

    it 'keeps the reflections of the items that stay when a picture-only item is deleted' do
      question.body['data'].each { |row| row['payload'] = '' }
      question.save!
      host = host_with_reflection_block(question)
      rows = rows_of(question)
      rows.delete_at(0)

      perform_enqueued_jobs { described_class.call(question, params_for(body: { data: rows })) }

      expect(reflections_of(host).map(&:first).tally).to eq('rank_food' => 2, 'rank_exercise' => 2)
    end

    it 'keeps the reflections of an item whose text starts with the deleted item text' do
      question.body['data'][0]['payload'] = 'Sleep'
      question.body['data'][1]['payload'] = 'Sleep - weekends'
      question.save!
      host = host_with_reflection_block(question)
      rows = rows_of(question)
      rows.delete_at(0)

      perform_enqueued_jobs { described_class.call(question, params_for(body: { data: rows })) }

      expect(reflections_of(host).map(&:first).tally).to eq('rank_food' => 2, 'rank_exercise' => 2)
    end

    it 'drops the reflections for a rank that no longer exists' do
      host = host_with_reflection_block(question)
      rows = rows_of(question)
      rows.delete_at(0)

      perform_enqueued_jobs { described_class.call(question, params_for(body: { data: rows })) }

      expect(reflections_of(host).map(&:second).uniq).to contain_exactly('1', '2')
    end

    it 'keeps the rank suffix when the item payload itself contains the separator' do
      question.body['data'][0]['payload'] = 'Work - life'
      question.save!
      host = host_with_reflection_block(question)
      rows = rows_of(question)
      rows[0]['payload'] = 'Balance'

      perform_enqueued_jobs { described_class.call(question, params_for(body: { data: rows })) }

      expect(reflections_of(host)).to include(
        ['rank_sleep', '1', 'Balance - 1'],
        ['rank_sleep', '2', 'Balance - 2'],
        ['rank_sleep', '3', 'Balance - 3']
      )
    end
  end

  describe 'naming an item in a later save' do
    def with_unnamed_row(payloads)
      question.body['data'] = payloads.map do |payload, name|
        { 'id' => SecureRandom.uuid, 'payload' => payload, 'variable' => { 'name' => name } }
      end
      question.save!
      question
    end

    def save(rows)
      perform_enqueued_jobs { described_class.call(question, params_for(body: { data: rows })) }
    end

    it 'keeps the labels of picture-only items when the added item gets a name' do
      with_unnamed_row([['', 'rank_cat'], ['', 'rank_dog'], ['', '']])
      host = host_with_reflection_block(question)
      rows = rows_of(question)
      rows[2]['payload'] = 'Exercise'
      rows[2]['variable']['name'] = 'rank_ex'

      save(rows)

      labels = reflections_of(host).select { |variable, _, _| %w[rank_cat rank_dog].include?(variable) }
      expect(labels.map(&:third)).to all(start_with(' - '))
    end

    it 'gives the newly named item and every other item a reflection for each rank' do
      with_unnamed_row([['Sleep', 'rank_sleep'], ['Food', 'rank_food'], ['', '']])
      host = host_with_reflection_block(question)
      rows = rows_of(question)
      rows[2]['payload'] = 'Exercise'
      rows[2]['variable']['name'] = 'rank_ex'

      save(rows)

      expect(reflections_of(host).map { |variable, value, _| [variable, value] })
        .to match_array(%w[rank_sleep rank_food rank_ex].product(%w[1 2 3]))
    end

    it 'drops the reflections of an item whose name is cleared' do
      host = host_with_reflection_block(question)
      rows = rows_of(question)
      rows[2]['variable']['name'] = ''

      save(rows)

      expect(reflections_of(host).map { |variable, value, _| [variable, value] })
        .to match_array(%w[rank_sleep rank_food].product(%w[1 2]))
    end

    it 'adds no duplicate reflection when a name is cleared and given back' do
      host = host_with_reflection_block(question)
      rows = rows_of(question)
      rows[2]['variable']['name'] = ''
      save(rows)

      back = rows_of(question.reload)
      back[2]['variable']['name'] = 'rank_exercise'
      save(back)

      pairs = reflections_of(host).map { |variable, value, _| [variable, value] }
      expect(pairs.tally.values).to all(eq(1))
      expect(pairs).to match_array(%w[rank_sleep rank_food rank_exercise].product(%w[1 2 3]))
    end

    it 'adds no duplicate reflection when one name is cleared and another given in one save' do
      host = host_with_reflection_block(question)
      rows = rows_of(question)
      rows[2]['variable']['name'] = ''
      save(rows)

      mixed = rows_of(question.reload)
      mixed[2]['variable']['name'] = 'rank_study'
      mixed[1]['variable']['name'] = ''
      save(mixed)

      pairs = reflections_of(host).map { |variable, value, _| [variable, value] }
      expect(pairs.tally.values).to all(eq(1))
      expect(pairs).to match_array(%w[rank_sleep rank_study].product(%w[1 2]))
    end
  end
end
