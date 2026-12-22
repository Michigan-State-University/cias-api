# frozen_string_literal: true

RSpec.describe Question::ExternalLink, type: :model do
  describe 'Question::ExternalLink' do
    subject(:question_external_link) { build(:question_external_link) }

    it { should belong_to(:question_group) }
    it { should be_valid }

    it 'defaults interpolate_variables setting to false' do
      expect(question_external_link.settings['interpolate_variables']).to be(false)
    end

    describe 'validation of question assignments' do
      let(:question) { build(:question_external_link, question_group: question_group) }

      it_behaves_like 'cannot be assigned to sms session'
      it_behaves_like 'can be assigned to classic session'
    end

    describe 'instance methods' do
      let(:question_external_link) { create(:question_external_link) }

      describe '#variable_clone_prefix' do
        it 'sets correct variable with empty taken variables' do
          expect(question_external_link.variable_clone_prefix([])).to eq('clone_external_link_var')
        end

        it 'sets correct variable with passed taken variables' do
          expect(question_external_link.variable_clone_prefix(%w[clone_external_link_var
                                                                 clone1_external_link_var])).to eq('clone2_external_link_var')
        end
      end

      describe 'translation' do
        let(:translator) { V1::Google::TranslationService.new }
        let(:source_language_name_short) { 'en' }
        let(:destination_language_name_short) { 'pl' }

        it '#translate_title' do
          question_external_link.translate_title(translator, source_language_name_short, destination_language_name_short)
          expect(question_external_link.title).to include('from=>en to=>pl text=>External Link')
        end

        it '#translate_subtitle' do
          question_external_link.translate_subtitle(translator, source_language_name_short, destination_language_name_short)
          expect(question_external_link.subtitle).to equal(nil)
        end
      end

      describe '#question_variables' do
        it 'returns correct variables' do
          expect(question_external_link.question_variables).to contain_exactly('external_link_var')
        end

        it 'returns correct amount of variables' do
          expect(question_external_link.question_variables.size).to eq 1
        end
      end

      describe '#prepare_to_display' do
        let(:template_url) { 'https://example.com/m/3?t=.:ra.code:.&arm=.:arm:.' }
        let(:interpolate_variables) { true }
        let(:question_external_link) do
          create(
            :question_external_link,
            settings: described_class.assign_default_values('settings').merge('interpolate_variables' => interpolate_variables),
            body: {
              data: [{ payload: template_url }],
              variable: { name: 'external_link_var' }
            }
          )
        end

        context 'when interpolate_variables is false' do
          let(:interpolate_variables) { false }

          it 'leaves the payload unchanged' do
            question_external_link.prepare_to_display('ra.code' => '482917', 'arm' => 'intervention')

            expect(question_external_link.body.dig('data', 0, 'payload')).to eq(template_url)
          end
        end

        context 'when interpolate_variables is missing from legacy settings' do
          before do
            question_external_link.settings = question_external_link.settings.except('interpolate_variables')
          end

          it 'leaves the payload unchanged' do
            question_external_link.prepare_to_display('ra.code' => '482917', 'arm' => 'intervention')

            expect(question_external_link.body.dig('data', 0, 'payload')).to eq(template_url)
          end
        end

        context 'when answers_var_values is nil' do
          it 'leaves the payload unchanged' do
            question_external_link.prepare_to_display(nil)

            expect(question_external_link.body.dig('data', 0, 'payload')).to eq(template_url)
          end
        end

        context 'when interpolate_variables is true' do
          it 'interpolates safe string and numeric variables into query values without persisting' do
            question_external_link.prepare_to_display('ra.code' => 482_917, 'arm' => 'group_a-1')

            expect(question_external_link.body.dig('data', 0, 'payload')).to eq('https://example.com/m/3?t=482917&arm=group_a-1')
            expect(question_external_link.reload.body.dig('data', 0, 'payload')).to eq(template_url)
          end

          it 'accepts a value at the 64 character limit' do
            question_external_link.prepare_to_display('ra.code' => 'a' * 64, 'arm' => 'b')

            expect(question_external_link.body.dig('data', 0, 'payload')).to eq("https://example.com/m/3?t=#{'a' * 64}&arm=b")
          end

          it 'replaces missing variables with empty string even when var hash is empty' do
            question_external_link.prepare_to_display({})

            expect(question_external_link.body.dig('data', 0, 'payload')).to eq('https://example.com/m/3?t=&arm=')
          end

          it 'blocks name and cross-session name variables' do
            question_external_link.body['data'][0]['payload'] = 'https://example.com/m/3?a=.:name:.&b=.:s1.name:.&c=.:ra.code:.'
            question_external_link.prepare_to_display('name' => 'Jane', 's1.name' => 'Jane', 'ra.code' => 'FROG27')

            expect(question_external_link.body.dig('data', 0, 'payload')).to eq('https://example.com/m/3?a=&b=&c=FROG27')
          end

          it 'rejects unsafe characters, overlong values, and non-scalar values' do
            question_external_link.body['data'][0]['payload'] = 'https://example.com/m/3?a=.:email:.&b=.:full_name:.&c=.:long:.&d=.:obj:.'
            question_external_link.prepare_to_display(
              'email' => 'a@b.com',
              'full_name' => 'Jane Doe',
              'long' => 'a' * 65,
              'obj' => { 'name' => 'Jane' }
            )

            expect(question_external_link.body.dig('data', 0, 'payload')).to eq('https://example.com/m/3?a=&b=&c=&d=')
          end

          it 'does not interpolate placeholders in path or query keys and preserves untouched params' do
            question_external_link.body['data'][0]['payload'] = 'https://example.com/.:path:.?flag&note=hello%20world&.:key:.=.:ra.code:.'
            question_external_link.prepare_to_display('path' => 'secret', 'key' => 'k', 'ra.code' => '482917')

            expect(question_external_link.body.dig('data', 0, 'payload')).to eq('https://example.com/.:path:.?flag&note=hello%20world&.:key:.=482917')
          end

          it 'ignores non-HTTP schemes' do
            question_external_link.body['data'][0]['payload'] = 'javascript:alert(1)?t=.:ra.code:.'
            question_external_link.prepare_to_display('ra.code' => '482917')

            expect(question_external_link.body.dig('data', 0, 'payload')).to eq('javascript:alert(1)?t=.:ra.code:.')
          end

          it 'ignores placeholders in the host' do
            question_external_link.body['data'][0]['payload'] = 'https://.:host:..example.com/m/3?t=.:ra.code:.'
            question_external_link.prepare_to_display('host' => 'evil', 'ra.code' => '482917')

            expect(question_external_link.body.dig('data', 0, 'payload')).to eq('https://.:host:..example.com/m/3?t=.:ra.code:.')
          end

          it 'ignores malformed URLs without raising' do
            question_external_link.body['data'][0]['payload'] = 'https://example.com/bad url?t=.:ra.code:.'
            question_external_link.prepare_to_display('ra.code' => '482917')

            expect(question_external_link.body.dig('data', 0, 'payload')).to eq('https://example.com/bad url?t=.:ra.code:.')
          end

          it 'ignores a non-string payload without raising' do
            question_external_link.body['data'][0]['payload'] = 42

            expect { question_external_link.prepare_to_display('ra.code' => '482917') }.not_to raise_error
            expect(question_external_link.body.dig('data', 0, 'payload')).to eq(42)
          end
        end
      end
    end
  end
end
