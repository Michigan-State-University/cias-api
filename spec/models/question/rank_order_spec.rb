# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Question::RankOrder, type: :model do
  subject(:question) { create(:question_rank_order) }

  it 'is required by default' do
    expect(question.settings['required']).to be true
  end

  it 'exposes one CSV column per item' do
    expect(question.csv_header_names).to eq(%w[rank_sleep rank_food rank_exercise])
  end

  it 'lists every item variable' do
    expect(question.question_variables).to eq(%w[rank_sleep rank_food rank_exercise])
  end

  it 'prefixes every item variable when cloned' do
    question.variable_clone_prefix([])

    expect(question.question_variables).to eq(%w[clone_rank_sleep clone_rank_food clone_rank_exercise])
  end

  it 'avoids a clone prefix that is already taken' do
    question.variable_clone_prefix(['clone_rank_sleep'])

    expect(question.question_variables.first).to eq('clone1_rank_sleep')
  end

  it 'translates every item payload and keeps the original' do
    translator = instance_double(V1::Google::TranslationService)
    allow(translator).to receive(:translate) { |text, _from, _to| "PL #{text}" }

    question.translate_body(translator, 'en', 'pl')

    expect(question.body['data'].pluck('payload')).to eq(['PL Sleep', 'PL Food', 'PL Exercise'])
    expect(question.body['data'].pluck('original_text')).to eq(%w[Sleep Food Exercise])
  end

  it 'extracts variables from params' do
    params = { body: { data: [{ variable: { name: 'rank_a' } }, { variable: { name: '' } }] } }

    expect(question.extract_variables_from_params(params)).to eq([{ 'name' => 'rank_a' }])
  end

  it 'rejects a body whose item has no payload' do
    question.body = { 'data' => [{ 'variable' => { 'name' => 'rank_a' } }] }

    expect(question).not_to be_valid
  end

  it 'rejects a second item that has no variable' do
    question.body = {
      'data' => [
        { 'payload' => 'A', 'variable' => { 'name' => 'rank_a' } },
        { 'payload' => 'B' }
      ]
    }

    expect(question).not_to be_valid
  end

  it 'rejects two items that share one variable name' do
    question.body = {
      'data' => [
        { 'payload' => 'A', 'variable' => { 'name' => 'rank_dup' } },
        { 'payload' => 'B', 'variable' => { 'name' => 'rank_dup' } }
      ]
    }

    expect(question).not_to be_valid
    expect(question.errors[:base]).to include('Variable names must be unique within the question')
  end

  it 'rejects two items whose variable names differ only in letter case' do
    question.body = {
      'data' => [
        { 'payload' => 'A', 'variable' => { 'name' => 'Rank_Dup' } },
        { 'payload' => 'B', 'variable' => { 'name' => 'rank_dup' } }
      ]
    }

    expect(question).not_to be_valid
    expect(question.errors[:base]).to include('Variable names must be unique within the question')
  end

  it 'accepts two items that both have a blank variable name' do
    question.body = {
      'data' => [
        { 'payload' => 'A', 'variable' => { 'name' => '' } },
        { 'payload' => 'B', 'variable' => { 'name' => '' } }
      ]
    }

    question.valid?

    expect(question.errors[:base]).not_to include('Variable names must be unique within the question')
  end
end
