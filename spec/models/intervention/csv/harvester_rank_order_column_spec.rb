# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Intervention::Csv::Harvester do
  let(:participant) { create(:user, :confirmed, :participant) }
  let!(:intervention) { create(:intervention) }
  let!(:session) { create(:session, intervention: intervention, variable: 'sess1') }
  let!(:question_group) { create(:question_group, session: session) }
  let!(:question) { create(:question_rank_order, question_group: question_group) }
  let!(:user_session) { create(:user_session, user: participant, session: session) }

  def answer_with(ranks, skipped: false)
    Answer::RankOrder.create!(
      question: question, user_session: user_session, skipped: skipped,
      body: { 'data' => ranks.map { |var, value| { 'var' => var, 'value' => value } } }
    )
  end

  def cell(variable)
    harvester = described_class.new(intervention.sessions, nil).collect
    index = harvester.header.index("sess1.#{variable}")
    [index, index && harvester.rows.first[index]]
  end

  it 'adds one column per item' do
    answer_with([%w[rank_sleep 2], %w[rank_food 1], %w[rank_exercise 3]])

    expect(cell('rank_sleep').first).to be_present
    expect(cell('rank_food').first).to be_present
    expect(cell('rank_exercise').first).to be_present
  end

  it 'writes the rank into each column' do
    answer_with([%w[rank_sleep 2], %w[rank_food 1], %w[rank_exercise 3]])

    expect(cell('rank_sleep').last).to eq('2')
    expect(cell('rank_food').last).to eq('1')
  end

  it 'falls back to the default value when the answer was skipped' do
    answer_with([], skipped: true)

    expect(cell('rank_sleep').last).to eq(described_class::DEFAULT_VALUE)
  end
end
