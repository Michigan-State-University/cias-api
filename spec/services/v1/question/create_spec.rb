# frozen_string_literal: true

RSpec.describe V1::Question::Create do
  subject { described_class.call(question_group_load, question_params) }

  let(:question_group) { create(:question_group) }
  let!(:questions) { create_list(:question_single, 3, title: 'Question Id Title', question_group: question_group) }
  let(:question_group_load) { QuestionGroup.includes(:questions).find(question_group.id) }
  let(:blocks) { [] }
  let(:question_params) do
    {
      type: 'Question::Multiple',
      position: 99,
      title: 'Question Test 1',
      subtitle: 'test 1',
      formulas: [{
        payload: 'test',
        patterns: [
          {
            match: '= 5',
            target: [{
              type: 'Session',
              probability: '100',
              id: ''
            }]
          },
          {
            match: '> 5',
            target: [{
              type: 'Question',
              probability: '100',
              id: ''
            }]
          }
        ]
      }],
      body: {
        data: [
          {
            payload: 'create1',
            variable: {
              name: 'test1',
              value: '1'
            }
          },
          {
            payload: 'create2',
            variable: {
              name: 'test2',
              value: '2'
            }
          }
        ]
      },
      narrator: {
        blocks: blocks,
        settings: {
          voice: true,
          animation: true,
          character: 'peedy'
        }
      }
    }
  end
  let!(:position) { question_group.questions.last.position }

  describe 'params are valid' do
    let(:result) do
      described_class.call(question_group_load, question_params)
    end

    it 'question have right position' do
      expect(result.position).to be(position + 1)
    end

    it 'change question count by 1' do
      expect { subject }.to change(Question, :count).by(1)
    end
  end

  context 'with a rank order question' do
    # Explicit id-less body: the :question_rank_order factory bakes an id into every row and would hide the gap.
    let(:rank_order_params) do
      ActionController::Parameters.new(
        type: 'Question::RankOrder',
        title: 'x',
        body: { data: [{ payload: 'Sleep', variable: { name: 'c_sleep' } }, { payload: 'Food', variable: { name: 'c_food' } }] }
      ).permit!
    end
    let(:rank_order) { described_class.call(question_group_load, rank_order_params) }

    it 'gives every item an id' do
      expect(rank_order.body['data'].pluck('id')).to all(be_present)
    end

    it 'attaches an item image to a rank order question created through the service' do
      item_id = rank_order.body['data'].first['id']
      expect(item_id).to be_present # nil would match the first id-less row and hide the gap
      file = FactoryHelpers.upload_file('spec/factories/images/test_image_1.jpg', 'image/jpeg', true)

      expect { V1::Question::AnswerImage::Create.call(rank_order, item_id, file) }.not_to raise_error
      expect(rank_order.answer_images.count).to eq(1)
      expect(rank_order.reload.body['data'].first['image_id']).to eq(rank_order.answer_images.first.id)
    end
  end
end
