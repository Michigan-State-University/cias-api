# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Answer::RankOrder, type: :model do
  subject(:answer) { build(:answer_rank_order) }

  let(:good_rows) do
    [
      { 'var' => 'rank_sleep', 'value' => '1' },
      { 'var' => 'rank_food', 'value' => '2' },
      { 'var' => 'rank_exercise', 'value' => '3' }
    ]
  end

  def rows_with(index, row)
    good_rows.dup.tap { |rows| rows[index] = row }
  end

  it 'accepts a full ranking' do
    expect(answer).to be_valid
  end

  it 'reads the rank back out of the encrypted body' do
    answer.save!

    expect(answer.reload.body_data.pluck('value')).to eq(%w[1 2 3])
  end

  it 'rejects a repeated rank' do
    answer.body = { 'data' => rows_with(1, { 'var' => 'rank_food', 'value' => '1' }) }

    expect(answer).not_to be_valid
    expect(answer.errors[:body]).to include('ranks must be each of 1..3 exactly once')
  end

  it 'rejects a missing item' do
    answer.body = { 'data' => good_rows.first(2) }

    expect(answer).not_to be_valid
    expect(answer.errors[:body]).to include('must rank every item exactly once')
  end

  it 'rejects a variable that does not belong to the question' do
    answer.body = { 'data' => rows_with(2, { 'var' => 'not_mine', 'value' => '3' }) }

    expect(answer).not_to be_valid
    expect(answer.errors[:body]).to include('must rank every item exactly once')
  end

  it 'accepts a skipped answer with an empty body' do
    answer.skipped = true
    answer.body = { 'data' => [] }

    expect(answer).to be_valid
  end

  it 'ignores items whose variable name is blank' do
    answer.question.body['data'] << { 'id' => SecureRandom.uuid, 'payload' => 'Unnamed', 'variable' => { 'name' => '' } }
    answer.question.save!

    expect(answer).to be_valid
  end

  it 'rejects a body row that is not an item' do
    answer.body = { 'data' => good_rows + ['x'] }

    expect { answer.save }.not_to raise_error
    expect(answer.save).to be(false)
    expect(answer.errors[:body]).to include('must be a list of ranked items')
  end

  it 'rejects a stray row even when the answer is skipped' do
    answer.skipped = true
    answer.body = { 'data' => good_rows + ['x'] }

    expect { answer.save }.not_to raise_error
    expect(answer.save).to be(false)
    expect(answer.errors[:body]).to include('must be a list of ranked items')
  end

  it 'rejects a body whose data is not a list' do
    answer.body = { 'data' => { 'var' => 'rank_sleep' } }

    expect { answer.save }.not_to raise_error
    expect(answer.save).to be(false)
    expect(answer.errors[:body]).to include('must be a list of ranked items')
  end

  it 'rejects a variable that is not a string' do
    answer.body = { 'data' => rows_with(0, { 'var' => 5, 'value' => '1' }) }

    expect { answer.save }.not_to raise_error
    expect(answer.errors[:body]).to include('must rank every item exactly once')
  end

  it 'rejects a rank that is not a scalar' do
    answer.body = { 'data' => rows_with(0, { 'var' => 'rank_sleep', 'value' => ['1'] }) }

    expect { answer.save }.not_to raise_error
    expect(answer.errors[:body]).to include('ranks must be each of 1..3 exactly once')
  end

  it 'rejects a rank that only starts with a digit' do
    answer.body = { 'data' => rows_with(1, { 'var' => 'rank_food', 'value' => '2x' }) }

    expect(answer).not_to be_valid
    expect(answer.errors[:body]).to include('ranks must be each of 1..3 exactly once')
  end

  it 'rejects rank zero' do
    answer.body = { 'data' => rows_with(0, { 'var' => 'rank_sleep', 'value' => '0' }) }

    expect(answer).not_to be_valid
    expect(answer.errors[:body]).to include('ranks must be each of 1..3 exactly once')
  end

  it 'accepts integer ranks' do
    answer.body = { 'data' => good_rows.each_with_index.map { |row, i| row.merge('value' => i + 1) } }

    expect(answer).to be_valid
  end

  it 'keeps an answer saved under an older question editable' do
    saved = create(:answer_rank_order, draft: true)
    saved.question.body['data'] << { 'id' => SecureRandom.uuid, 'payload' => 'Extra', 'variable' => { 'name' => 'rank_extra' } }
    saved.question.save!

    expect do
      saved.user_session.answers.where(draft: true).find_each { |fresh| fresh.update!(alternative_branch: true) }
    end.not_to raise_error
    expect(saved.reload.alternative_branch).to be(true)
  end

  it 'rejects a new answer that has no body and is not skipped' do
    fresh = described_class.new(question: answer.question)

    expect(fresh).not_to be_valid
    expect(fresh.errors[:body]).to include('must rank every item exactly once')
  end

  it 'validates a repeated answer loaded from the database when its body changes' do
    saved = create(:answer_rank_order)
    reloaded = described_class.find(saved.id)
    reloaded.body = { 'data' => rows_with(1, { 'var' => 'rank_food', 'value' => '1' }) }

    expect(reloaded).not_to be_valid
    expect(reloaded.errors[:body]).to include('ranks must be each of 1..3 exactly once')
  end

  it 'validates a saved skipped answer once it stops being skipped' do
    saved = create(:answer_rank_order, skipped: true, body: { 'data' => [] })
    reloaded = described_class.find(saved.id)
    reloaded.skipped = false

    expect(reloaded).not_to be_valid
    expect(reloaded.errors[:body]).to include('must rank every item exactly once')
  end

  it 'stores an integer rank as a string' do
    answer.body = { 'data' => [
      { 'var' => 'rank_sleep', 'value' => 1 },
      { 'var' => 'rank_food', 'value' => 2 },
      { 'var' => 'rank_exercise', 'value' => 3 }
    ] }
    answer.save!

    expect(answer.reload.body_data.pluck('value')).to eq(%w[1 2 3])
  end
end
