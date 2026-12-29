# frozen_string_literal: true

RSpec.describe Answer::Phone, type: :model do
  describe '#preferred_time_enabled?' do
    let(:question) { create(:question_phone) }
    let(:answer) { described_class.find(create(:answer_phone, question: question).id) }

    it 'is enabled when the setting is true' do
      question.update!(settings: question.settings.merge('preferred_time' => true))

      expect(answer.preferred_time_enabled?).to be true
    end

    it 'is disabled only for a literal false' do
      question.update!(settings: question.settings.merge('preferred_time' => false))

      expect(answer.preferred_time_enabled?).to be false
    end

    it 'is enabled for the string "false", because only a literal false disables' do
      question.update_column(:settings, { 'required' => true, 'preferred_time' => 'false' })

      expect(answer.preferred_time_enabled?).to be true
    end

    it 'is enabled when the key is absent' do
      question.update_column(:settings, { 'required' => true })

      expect(answer.preferred_time_enabled?).to be true
    end

    it 'is enabled when the answer has no question' do
      answer.update_column(:question_id, nil)

      expect(answer.reload.preferred_time_enabled?).to be true
    end
  end
end
