# frozen_string_literal: true

RSpec.describe V1::GeneratedReports::Create, type: :service do
  subject { described_class.call(report_template, report_user_session, dentaku_service) }

  let(:item_variables) do
    %w[ChallengesFindProvider ChallengesAskProvider ChallengesPractical ChallengesWorries ChallengesOther]
  end
  let(:section_formula) { item_variables.map { |name| "chal.#{name}" }.join(' + ') }

  let(:user) { create(:user, :confirmed, :participant) }
  let(:intervention) { create(:intervention) }
  let(:user_intervention) { create(:user_intervention, user: user, intervention: intervention) }

  let(:challenges_session) { create(:session, intervention: intervention, variable: 'chal', position: 1) }
  let(:report_session) { create(:session, intervention: intervention, variable: 'report', position: 2) }

  let(:challenges_question) do
    create(
      :question_multiple,
      question_group: create(:question_group, session: challenges_session),
      body: { data: item_variables.map { |name| { payload: '', variable: { name: name, value: '1' } } } }
    )
  end

  let(:challenges_user_session) do
    create(:user_session, user: user, session: challenges_session, user_intervention: user_intervention)
  end
  let(:report_user_session) do
    create(:user_session, user: user, session: report_session, user_intervention: user_intervention)
  end

  let(:report_template) { create(:report_template, session: report_session) }
  let!(:section) { create(:report_template_section, report_template: report_template, formula: section_formula) }

  let!(:variant_none) do
    create(:report_template_section_variant, report_template_section: section, formula_match: '== 0',
                                             content: 'Sum is 0')
  end
  let!(:variant_two) do
    create(:report_template_section_variant, report_template_section: section, formula_match: '== 2',
                                             content: 'Sum is 2')
  end
  let!(:variant_all) do
    create(:report_template_section_variant, report_template_section: section, formula_match: '== 5',
                                             content: 'Sum is 5')
  end

  let(:dentaku_service) do
    Calculations::DentakuService.new(
      V1::UserInterventionService.new(report_user_session.user_intervention_id, report_user_session.id).var_values
    ).tap(&:store_and_transform_values)
  end

  def answer_with(checked_variables)
    create(
      :answer_multiple,
      question: challenges_question,
      user_session: challenges_user_session,
      body: { data: checked_variables.each_with_index.map { |name, index| { 'var' => name, 'value' => '1', 'index' => index } } }
    )
  end

  before do
    allow_any_instance_of(Question).to receive(:execute_narrator).and_return(true)
    allow(V1::RenderPdfReport).to receive(:call).and_return('PDF TEMPLATE')
    report_user_session
  end

  context 'when the participant checked every option of the multiple question' do
    before { answer_with(item_variables) }

    it 'renders the variant matching the sum of 5' do
      expect { subject }.to change(GeneratedReport, :count).by(1)
      expect(V1::RenderPdfReport).to have_received(:call).with(
        hash_including(variants_to_generate: [have_attributes(content: 'Sum is 5')])
      )
    end
  end

  context 'when the participant checked only some options of the multiple question' do
    before { answer_with(item_variables.first(2)) }

    it 'zero-fills the unchecked options and renders the variant matching the sum of 2' do
      expect { subject }.to change(GeneratedReport, :count).by(1)
      expect(V1::RenderPdfReport).to have_received(:call).with(
        hash_including(variants_to_generate: [have_attributes(content: 'Sum is 2')])
      )
    end
  end

  context 'when the participant checked no option at all' do
    before do
      create(
        :answer_multiple,
        question: challenges_question,
        user_session: challenges_user_session,
        body: { data: [{ 'var' => '', 'value' => '' }] }
      )
    end

    it 'zero-fills every option and renders the variant matching the sum of 0' do
      expect { subject }.to change(GeneratedReport, :count).by(1)
      expect(V1::RenderPdfReport).to have_received(:call).with(
        hash_including(variants_to_generate: [have_attributes(content: 'Sum is 0')])
      )
    end
  end

  context 'when the multiple question was skipped' do
    before do
      create(
        :answer_multiple,
        question: challenges_question,
        user_session: challenges_user_session,
        skipped: true,
        body: { data: [{ 'var' => '', 'value' => '' }] }
      )
    end

    it 'does not zero-fill and does not render the section' do
      expect { subject }.not_to change(GeneratedReport, :count)
      expect(V1::RenderPdfReport).not_to have_received(:call)
    end
  end

  context 'when the only answer to the multiple question is a draft' do
    before do
      create(
        :answer_multiple,
        question: challenges_question,
        user_session: challenges_user_session,
        draft: true,
        body: { data: [{ 'var' => '', 'value' => '' }] }
      )
    end

    it 'does not zero-fill and does not render the section' do
      expect { subject }.not_to change(GeneratedReport, :count)
      expect(V1::RenderPdfReport).not_to have_received(:call)
    end
  end

  context 'when the multiple question lives in the report session itself' do
    let(:challenges_question) do
      create(
        :question_multiple,
        question_group: create(:question_group, session: report_session),
        body: { data: item_variables.map { |name| { payload: '', variable: { name: name, value: '1' } } } }
      )
    end
    let(:challenges_user_session) { report_user_session }
    let(:section_formula) { item_variables.join(' + ') }

    before { answer_with(item_variables.first(2)) }

    it 'zero-fills the unchecked options under their bare names' do
      expect { subject }.to change(GeneratedReport, :count).by(1)
      expect(V1::RenderPdfReport).to have_received(:call).with(
        hash_including(variants_to_generate: [have_attributes(content: 'Sum is 2')])
      )
    end
  end

  context 'when the challenges session was never answered' do
    it 'does not zero-fill and does not render the section' do
      expect { subject }.not_to change(GeneratedReport, :count)
      expect(V1::RenderPdfReport).not_to have_received(:call)
    end
  end

  context 'when the variant content interpolates a checked and an unchecked option' do
    let!(:variant_two) do
      create(:report_template_section_variant, report_template_section: section, formula_match: '== 2',
                                               content: 'A=.:chal.ChallengesFindProvider:. B=.:chal.ChallengesOther:.')
    end

    before { answer_with(item_variables.first(2)) }

    it 'prints the unchecked option as 0 and never as Not answered' do
      subject

      expect(V1::RenderPdfReport).to have_received(:call).with(
        hash_including(variants_to_generate: [have_attributes(content: 'A=1 B=0')])
      )
    end
  end

  context 'when the session has two report templates sharing one calculator' do
    let(:second_template) { create(:report_template, session: report_session, name: 'Second') }
    let(:second_section) do
      create(:report_template_section, report_template: second_template, formula: section_formula)
    end

    before do
      create(:report_template_section_variant, report_template_section: second_section, formula_match: '== 2',
                                               content: 'B=.:chal.ChallengesOther:.')
      variant_two.update!(content: 'B=.:chal.ChallengesOther:.')
      answer_with(item_variables.first(2))
    end

    it 'prints the unchecked option as 0 in every template, not only the first' do
      V1::GeneratedReports::GenerateUserSessionReports.call(report_user_session)

      rendered = []
      expect(V1::RenderPdfReport).to have_received(:call).twice do |args|
        rendered.concat(args[:variants_to_generate].map(&:content))
      end
      expect(rendered).to all(eq('B=0'))
    end
  end

  context 'when another question in the same session already answered the same variable' do
    let(:colliding_question) do
      create(
        :question_number,
        question_group: create(:question_group, session: challenges_session),
        body: { data: [{ payload: '' }], variable: { name: 'ChallengesOther' } }
      )
    end
    let(:section_formula) { 'chal.ChallengesOther' }

    before do
      answer_with(item_variables.first(2))
      create(
        :answer_number,
        question: colliding_question,
        user_session: challenges_user_session,
        body: { data: [{ 'var' => 'ChallengesOther', 'value' => '5' }] }
      )
    end

    it 'never overwrites the answered value with a zero' do
      expect { subject }.to change(GeneratedReport, :count).by(1)
      expect(V1::RenderPdfReport).to have_received(:call).with(
        hash_including(variants_to_generate: [have_attributes(content: 'Sum is 5')])
      )
    end
  end
end
