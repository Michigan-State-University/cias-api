# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Intervention::Csv::Harvester, type: :model do
  subject { described_class.new(intervention.sessions, nil) }

  let(:user) { create(:user, :confirmed, :admin) }

  describe '#collect_data' do
    context 'when session is Session::CatMh' do
      let!(:intervention) { create(:intervention) }
      let(:session) { create(:cat_mh_session, :with_test_type_and_variables, :with_mania_test_type_and_variables, intervention: intervention) }
      let!(:user_session) { create(:user_session, user: user, session: session) }
      let!(:answer_body1) do
        {
          'data' => [
            {
              'var' => 'dep_severity',
              'value' => '1'
            }
          ]
        }
      end
      let!(:answer_body2) do
        {
          'data' => [
            {
              'var' => 'dep_precision',
              'value' => '2'
            }
          ]
        }
      end
      let!(:answer_body3) do
        {
          'data' => [
            {
              'var' => 'm/hm_severity',
              'value' => '7.8'
            }
          ]
        }
      end
      let!(:answer1) { create(:answer_cat_mh, body: answer_body1, user_session: user_session) }
      let!(:answer2) { create(:answer_cat_mh, body: answer_body2, user_session: user_session) }
      let!(:answer3) { create(:answer_cat_mh, body: answer_body3, user_session: user_session) }

      it 'save every variables and scores to csv' do
        subject.collect
        expect(subject.header).to eq [:user_id, :email, "#{session.variable}.dep_severity", "#{session.variable}.dep_precision",
                                      "#{session.variable}.mhm_severity", "#{session.variable}.metadata.session_start",
                                      "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                      "#{session.variable}.metadata.finish_reason"]
        expect(subject.rows).to eq [[user_session.user_id, user_session.user.email, '1', '2', '7.8', user_session.answers.first.created_at, nil, nil, nil]]
      end
    end

    context 'when session is Session::Classic' do
      let(:questions) { Question.where(id: question.id).joins(:question_group) }
      let(:intervention) { create(:intervention) }
      let(:session) { build(:session, intervention: intervention) }
      let!(:user_session) { create(:user_session, user: user, session: session) }
      let!(:question_group) { create(:question_group_plain, session: session, position: 2) }

      context 'when single question' do
        let!(:question_body) do
          {
            'data' => [
              { 'value' => '1', 'payload' => '' },
              { 'value' => '2', 'payload' => '' }
            ],
            'variable' => { 'name' => 'test' }
          }
        end
        let!(:answer_body) do
          {
            'data' => [
              {
                'var' => 'test',
                'value' => '1'
              }
            ]
          }
        end
        let!(:question) { create(:question_single, question_group: question_group, body: question_body, position: 1) }
        let!(:answer) { create(:answer_single, question: question, body: answer_body, user_session: user_session) }

        it 'save every variables and scores to csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.test", "#{session.variable}.metadata.session_start",
                                        "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                        "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[answer.user_session.user_id, answer.user_session.user.email, '1', answer.user_session.answers.first.created_at, nil,
                                       nil, nil]]
        end

        context 'when the session was closed by an inactivity timeout' do
          before { user_session.update!(finished_at: DateTime.current, finish_reason: 'inactivity_timeout') }

          it 'reports why the session was closed' do
            subject.collect

            reason_index = subject.header.index("#{session.variable}.metadata.finish_reason")
            expect(subject.rows.first[reason_index]).to eq 'inactivity_timeout'
          end
        end

        context 'set correct order based on question group position' do
          let!(:second_question_group) { create(:question_group_plain, session: session, position: 1) }
          let!(:second_question_body) do
            {
              'data' => [
                { 'value' => '1', 'payload' => '' },
                { 'value' => '2', 'payload' => '' }
              ],
              'variable' => { 'name' => 'test_2' }
            }
          end
          let!(:second_answer_body) do
            {
              'data' => [
                {
                  'var' => 'test_2',
                  'value' => '2'
                }
              ]
            }
          end
          let!(:second_question) { create(:question_single, question_group: second_question_group, body: second_question_body, position: 2) }
          let!(:second_answer) { create(:answer_single, question: second_question, body: second_answer_body, user_session: user_session) }

          it 'save variables in correct order' do
            subject.collect
            expect(subject.header).to eq [:user_id, :email, "#{session.variable}.test_2", "#{session.variable}.test",
                                          "#{session.variable}.metadata.session_start", "#{session.variable}.metadata.session_end",
                                          "#{session.variable}.metadata.session_duration", "#{session.variable}.metadata.finish_reason"]
            expect(subject.rows).to eq [[answer.user_session.user_id, answer.user_session.user.email, '2', '1', answer.user_session.answers.first.created_at,
                                         nil, nil, nil]]
          end
        end
      end

      context 'when multiple question' do
        let!(:question_body) do
          {
            'data' => [
              {
                'payload' => '',
                'variable' => { 'name' => 'test_1', value: '1' }
              },
              {
                'payload' => '',
                'variable' => { 'name' => 'test_2', value: '2' }
              }
            ]
          }
        end
        let!(:answer_body) do
          {
            'data' => [
              {
                'var' => 'test_1',
                'value' => '1'
              },
              {
                'var' => 'test_2',
                'value' => '2'
              }
            ]
          }
        end
        let!(:question) { create(:question_multiple, question_group: question_group, body: question_body) }
        let!(:answer) { create(:answer_multiple, question: question, body: answer_body, user_session: user_session) }

        it 'save every variables and scores to csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.test_1", "#{session.variable}.test_2",
                                        "#{session.variable}.metadata.session_start", "#{session.variable}.metadata.session_end",
                                        "#{session.variable}.metadata.session_duration", "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[answer.user_session.user_id.to_s, answer.user_session.user.email.to_s, '1', '2', answer.created_at, nil,
                                       nil, nil]]
        end
      end

      context 'when free response' do
        let!(:question_body) do
          {
            'data' => [
              { 'payload' => '' }
            ],
            'variable' => { 'name' => 'test_1' }
          }
        end
        let!(:answer_body) do
          {
            'data' => [
              {
                'var' => 'test_1',
                'value' => '1'
              }
            ]
          }
        end
        let!(:question) { create(:question_free_response, question_group: question_group, body: question_body) }
        let!(:answer) do
          create(:answer_free_response, question: question, body: answer_body, user_session: user_session)
        end

        it 'save every variables and scores to csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.test_1", "#{session.variable}.metadata.session_start",
                                        "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                        "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[answer.user_session.user_id.to_s, answer.user_session.user.email.to_s, '1',
                                       answer.user_session.answers.first.created_at, nil, nil, nil]]
        end
      end

      context 'when number' do
        let!(:question_body) do
          {
            'data' => [
              { 'payload' => '' }
            ],
            'variable' => { 'name' => 'test_1' }
          }
        end
        let!(:answer_body) do
          {
            'data' => [
              {
                'var' => 'test_1',
                'value' => 1
              }
            ]
          }
        end
        let!(:question) { create(:question_number, question_group: question_group, body: question_body) }
        let!(:answer) { create(:answer_number, question: question, body: answer_body, user_session: user_session) }

        it 'save every variables and scores to csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.test_1", "#{session.variable}.metadata.session_start",
                                        "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                        "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[answer.user_session.user_id, answer.user_session.user.email, 1, answer.user_session.answers.first.created_at, nil, nil,
                                       nil]]
        end
      end

      context 'when grid' do
        let!(:question_body) do
          {
            'data' => [
              {
                'payload' => {
                  'rows' => [
                    { 'payload' => '', 'variable' => { 'name' => 'test_1' } },
                    { 'payload' => '', 'variable' => { 'name' => 'test_2' } }
                  ],
                  'columns' => [
                    { 'payload' => '', 'variable' => { 'value' => '1' } },
                    { 'payload' => '', 'variable' => { 'value' => '2' } }
                  ]
                }
              }
            ]
          }
        end
        let!(:answer_body) do
          {
            'data' => [
              {
                'var' => 'test_1',
                'value' => '1'
              },
              {
                'var' => 'test_2',
                'value' => '2'
              }
            ]
          }
        end
        let!(:question) { create(:question_grid, question_group: question_group, body: question_body) }
        let!(:answer) { create(:answer_grid, question: question, body: answer_body, user_session: user_session) }

        it 'save every variables and scores to csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.test_1", "#{session.variable}.test_2",
                                        "#{session.variable}.metadata.session_start", "#{session.variable}.metadata.session_end",
                                        "#{session.variable}.metadata.session_duration", "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[answer.user_session.user_id.to_s, answer.user_session.user.email, '1', '2',
                                       answer.user_session.answers.first.created_at, nil, nil, nil]]
        end
      end

      context 'when slider' do
        let!(:question_body) do
          {
            'data' => [
              { 'payload' => {
                'end_value' => '',
                'start_value' => ''
              } }
            ],
            'variable' => { 'name' => 'test_1' }
          }
        end
        let!(:answer_body) do
          {
            'data' => [
              {
                'var' => 'test_1',
                'value' => 1
              }
            ]
          }
        end
        let!(:question) { create(:question_slider, question_group: question_group, body: question_body) }
        let!(:answer) { create(:answer_slider, question: question, body: answer_body, user_session: user_session) }

        it 'save every variables and scores to csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.test_1", "#{session.variable}.metadata.session_start",
                                        "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                        "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[answer.user_session.user_id, answer.user_session.user.email, 1, answer.created_at, nil, nil, nil]]
        end
      end

      context 'when external link' do
        let!(:question_body) do
          {
            'data' => [
              { 'payload' => 'www.test.pl' }
            ],
            'variable' => { 'name' => 'site' }
          }
        end
        let!(:answer_body) do
          {
            'data' => [
              {
                'var' => 'site',
                'value' => true
              }
            ]
          }
        end
        let!(:question) { create(:question_external_link, question_group: question_group, body: question_body) }
        let!(:answer) do
          create(:answer_external_link, question: question, body: answer_body, user_session: user_session)
        end

        it 'save variable and the clicking on the link to csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.site", "#{session.variable}.metadata.session_start",
                                        "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                        "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[answer.user_session.user_id.to_s, answer.user_session.user.email.to_s, true,
                                       answer.user_session.answers.first.created_at, nil, nil, nil]]
        end
      end

      context 'when date' do
        let!(:question_body) do
          {
            'data' => [
              { 'payload' => '' }
            ],
            'variable' => { 'name' => 'date' }
          }
        end
        let!(:answer_body) do
          {
            'data' => [
              {
                'var' => 'date',
                'value' => '2012-12-12'
              }
            ]
          }
        end
        let!(:question) { create(:question_date, question_group: question_group, body: question_body) }
        let!(:answer) { create(:answer_date, question: question, body: answer_body, user_session: user_session) }

        it 'save variable and the clicking on the link to csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.date", "#{session.variable}.metadata.session_start",
                                        "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                        "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[answer.user_session.user_id.to_s, answer.user_session.user.email.to_s, '2012-12-12',
                                       answer.user_session.answers.first.created_at, nil, nil, nil]]
        end
      end

      context 'when date with human-readable format' do
        let!(:question_body) do
          {
            'data' => [
              { 'payload' => '' }
            ],
            'variable' => { 'name' => 'date' }
          }
        end
        let!(:answer_body) do
          {
            'data' => [
              {
                'var' => 'date',
                'value' => 'Tue Mar 10 2026'
              }
            ]
          }
        end
        let!(:question) { create(:question_date, question_group: question_group, body: question_body) }
        let!(:answer) { create(:answer_date, question: question, body: answer_body, user_session: user_session) }

        it 'normalizes the date to ISO 8601 format' do
          subject.collect
          expect(subject.rows).to eq [[answer.user_session.user_id.to_s, answer.user_session.user.email.to_s, '2026-03-10',
                                       answer.user_session.answers.first.created_at, nil, nil, nil]]
        end
      end

      context 'when phone' do
        let!(:question_body) do
          {
            'data' => [
              { 'payload' => '' }
            ],
            'variable' => { 'name' => 'phone' }
          }
        end
        let!(:answer_body) do
          {
            'data' => [
              {
                'var' => 'phone',
                'value' => { 'iso' => 'PL', 'number' => '123123123', 'prefix' => '+48', 'confirmed' => true }
              }
            ]
          }
        end
        let!(:question) { create(:question_phone, question_group: question_group, body: question_body) }
        let!(:answer) { create(:answer_phone, question: question, body: answer_body, user_session: user_session) }

        it 'save variable and the value to csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.phone", "#{session.variable}.metadata.session_start",
                                        "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                        "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[answer.user_session.user_id.to_s, answer.user_session.user.email.to_s, '{provided_number => +48123123123}',
                                       answer.user_session.answers.first.created_at, nil, nil, nil]]
        end

        context 'with a time zone but no time ranges' do
          let!(:answer_body) do
            {
              'data' => [
                {
                  'var' => 'phone',
                  'value' => { 'iso' => 'PL', 'number' => '123123123', 'prefix' => '+48', 'confirmed' => true, 'timezone' => 'Europe/Warsaw' }
                }
              ]
            }
          end
          let!(:answer) { create(:answer_phone, question: question, body: answer_body, user_session: user_session) }

          it 'keeps the time zone in the csv' do
            subject.collect
            expect(subject.rows).to eq [[answer.user_session.user_id.to_s, answer.user_session.user.email.to_s,
                                         '{provided_number => +48123123123, timezone => Europe/Warsaw}',
                                         answer.user_session.answers.first.created_at, nil, nil, nil]]
          end
        end

        context 'with selected time ranges' do
          let!(:answer_body) do
            {
              'data' => [
                {
                  'var' => 'phone',
                  'value' => { 'iso' => 'PL',
                               'number' => '123123123',
                               'prefix' => '+48',
                               'confirmed' => true,
                               'time_ranges' => [{ 'from' => 7, 'to' => 9, 'label' => 'early_morning' }],
                               'timezone' => 'Europe/Warsaw' }
                }
              ]
            }
          end
          let!(:answer) { create(:answer_phone, question: question, body: answer_body, user_session: user_session) }

          # rubocop:disable Layout/LineLength
          it 'save variable and the value to csv' do
            subject.collect
            expect(subject.header).to eq [:user_id, :email, "#{session.variable}.phone", "#{session.variable}.metadata.session_start",
                                          "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration", "#{session.variable}.metadata.finish_reason"]
            expect(subject.rows).to eq [[answer.user_session.user_id.to_s, answer.user_session.user.email.to_s,
                                         '{provided_number => +48123123123, selected_time_ranges => [{"from"=>7, "to"=>9, "label"=>"early_morning"}], timezone => Europe/Warsaw}',
                                         answer.user_session.answers.first.created_at, nil, nil, nil]]
          end
          # rubocop:enable Layout/LineLength
        end
      end

      context 'when currency' do
        let!(:question_body) do
          {
            'data' => [
              { 'payload' => '' }
            ],
            'variable' => { 'name' => 'currency' }
          }
        end
        let!(:answer_body) do
          {
            'data' => [
              {
                'var' => 'currency',
                'value' => '1000 USD'
              }
            ]
          }
        end
        let!(:question) { create(:question_currency, question_group: question_group, body: question_body) }
        let!(:answer) { create(:answer_currency, question: question, body: answer_body, user_session: user_session) }

        it 'save variable and the value to csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.currency", "#{session.variable}.metadata.session_start",
                                        "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                        "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[answer.user_session.user_id.to_s, answer.user_session.user.email.to_s, '1000 USD', answer.created_at, nil,
                                       nil, nil]]
        end
      end

      context 'when exist questions without answers' do
        let!(:question_1_body) do
          {
            'data' => [
              { 'value' => '1', 'payload' => '' },
              { 'value' => '2', 'payload' => '' }
            ],
            'variable' => { 'name' => 'var_1' }
          }
        end
        let!(:answer_1_body) do
          {
            'data' => [
              {
                'var' => 'var_1',
                'value' => '1'
              }
            ]
          }
        end
        let!(:question_2_body) do
          {
            'data' => [
              {
                'payload' => '',
                'variable' => { 'name' => 'var_2', value: '1' }
              },
              {
                'payload' => '',
                'variable' => { 'name' => 'var_3', value: '2' }
              }
            ]
          }
        end
        let!(:question1) do
          create(:question_single, question_group: question_group, body: question_1_body, position: 1)
        end
        let!(:question2) do
          create(:question_multiple, question_group: question_group, body: question_2_body, position: 2)
        end
        let!(:question3) { create(:question_name, question_group: question_group, position: 3) }
        let!(:questions) do
          Question.joins(:question_group).where(id: [question1.id, question2.id, question3.id]).order(:position)
        end
        let!(:answer1) do
          create(:answer_single, question: question1, body: answer_1_body, user_session: user_session)
        end
        let!(:answer2) do
          create(:answer_name, user_session: user_session, question: question3, body: { data: [
                   { 'var' => '.:name:.', 'value' => { 'name' => 'John', 'phonetic_name' => 'John' } }
                 ] })
        end

        it 'save nil values for each variable unanswered questions' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.var_1", "#{session.variable}.var_2", "#{session.variable}.var_3",
                                        "#{session.variable}.metadata.phonetic_name", "#{session.variable}.metadata.session_start",
                                        "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                        "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [
            [
              answer1.user_session.user_id.to_s,
              answer1.user_session.user.email.to_s,
              '1', nil, nil, { 'name' => 'John', 'phonetic_name' => 'John' },
              answer1.created_at, nil, nil, nil
            ]
          ]
        end
      end

      context 'when third party question' do
        let(:report_template) { create(:report_template, :third_party, name: 'report_name') }
        let!(:question_body) do
          { 'data' =>
             [{ 'value' => 'test@tes.com', 'payload' => '<p>Option A</p>', 'numeric_value' => '1', 'report_template_ids' => [report_template.id] },
              { 'value' => 'test2@tes.com', 'payload' => '<p>Option B</p>', 'numeric_value' => '2', 'report_template_ids' => [] }],
            'variable' => { 'name' => 'third_party' } }
        end
        let!(:answer_body) do
          { 'data' => [{ 'value' => 'test@tes.com', 'report_template_ids' => [report_template.id], 'index' => 0, 'var' => 'third_party',
                         'numeric_value' => '1' }] }
        end
        let!(:question) { create(:question_third_party, question_group: question_group, body: question_body, position: 1) }
        let!(:answer) { create(:answer_third_party, question: question, body: answer_body, user_session: user_session) }

        it 'save every variables and scores to csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.third_party", "#{session.variable}.metadata.session_start",
                                        "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                        "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[answer.user_session.user_id, answer.user_session.user.email,
                                       { 'value' => 'test@tes.com', 'numeric_value' => '1', 'report_template' => ['report_name'] },
                                       answer.user_session.answers.first.created_at, nil, nil, nil]]
        end
      end

      context 'when we have the two sessions of the same intervention' do
        let!(:question) { create(:question_single, question_group: question_group, body: question_body, position: 1) }
        let!(:answer) { create(:answer_single, question: question, body: answer_body, user_session: user_session) }
        let!(:question2) { create(:question_single, question_group: question_group2, body: question_body2, position: 2) }
        let!(:answer2) do
          create(:answer_single, question: question2, body: answer_body2, user_session: user_session2)
        end
        let(:session) { build(:session, position: 1) }
        let(:session2) { build(:session, position: 2) }
        let!(:intervention) { create(:intervention, sessions: [session, session2]) }
        let!(:user_session2) { create(:user_session, user: user, session: session2) }
        let!(:question_group2) { create(:question_group_plain, session: session2) }
        let(:question_body) do
          {
            'data' => [
              { 'value' => '1', 'payload' => '' },
              { 'value' => '2', 'payload' => '' }
            ],
            'variable' => { 'name' => 'test' }
          }
        end
        let(:answer_body) do
          {
            'data' => [
              {
                'var' => 'test',
                'value' => '1'
              }
            ]
          }
        end
        let(:question_body2) do
          {
            'data' => [
              { 'value' => '3', 'payload' => '' },
              { 'value' => '4', 'payload' => '' }
            ],
            'variable' => { 'name' => 'test_2' }
          }
        end
        let(:answer_body2) do
          {
            'data' => [
              {
                'var' => 'test_2',
                'value' => '3'
              }
            ]
          }
        end

        it 'save the values into one row' do
          subject.collect
          expect(subject.rows.size).to eq 1
          expect(subject.rows).to eq [[answer2.user_session.user_id.to_s, answer2.user_session.user.email.to_s, '1', answer.created_at, nil, nil, nil,
                                       '3', answer2.created_at, nil, nil, nil]]
        end
      end

      context 'when question is skipped' do
        let!(:question_body) do
          {
            'data' => [
              { 'value' => '1', 'payload' => '' },
              { 'value' => '2', 'payload' => '' }
            ],
            'variable' => { 'name' => 'test' }
          }
        end
        let!(:answer_body) do
          {
            'data' => [
              {
                'var' => 'test',
                'value' => nil
              }
            ]
          }
        end
        let!(:question) { create(:question_single, question_group: question_group, body: question_body) }
        let!(:answer) { create(:answer_single, question: question, body: answer_body, skipped: true, user_session: user_session) }

        it 'save every variables and scores to csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.test", "#{session.variable}.metadata.session_start",
                                        "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                        "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[answer.user_session.user_id, answer.user_session.user.email, 888, answer.created_at, nil, nil, nil]]
        end
      end

      context 'when session is finished' do
        let!(:question_body) do
          {
            'data' => [
              { 'value' => '1', 'payload' => '' },
              { 'value' => '2', 'payload' => '' }
            ],
            'variable' => { 'name' => 'test' }
          }
        end
        let!(:user_session) { create(:user_session, session: session, user: user) }
        let!(:question) { create(:question_single, question_group: question_group, body: question_body) }
        let!(:answer) { create(:answer_single, question: question, skipped: true, user_session: user_session) }

        before do
          user_session.update!(finished_at: answer.created_at + 5.hours)
        end

        it 'correctly shows an end date & session duration' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.test", "#{session.variable}.metadata.session_start",
                                        "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                        "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[user_session.user.id, user_session.user.email, 888, user_session.answers.first.created_at, user_session.finished_at,
                                       '05:00:00', nil]]
        end

        context 'when more than 1 session is finished' do
          subject { described_class.new(intervention1.sessions, nil) }

          let!(:question_body) do
            {
              'data' => [
                { 'value' => '1', 'payload' => '' },
                { 'value' => '2', 'payload' => '' }
              ],
              'variable' => { 'name' => 'test' }
            }
          end
          let!(:intervention1) { create(:intervention) }
          let!(:session1) { create(:session, intervention: intervention1, position: 1) }
          let!(:user_session1) { create(:user_session, session: session1, user: user) }
          let!(:question_group1) { create(:question_group_plain, session: session1) }
          let!(:question1) { create(:question_single, question_group: question_group1, body: question_body) }
          let!(:answer1) { create(:answer_single, question: question1, skipped: true, user_session: user_session1) }
          let!(:session2) { create(:session, intervention: intervention1, position: 2) }
          let!(:question_group2) { create(:question_group_plain, session: session2) }
          let!(:user_session2) { create(:user_session, session: session2, user: user) }
          let!(:question2) { create(:question_single, question_group: question_group2, body: question_body) }
          let!(:answer2) { create(:answer_single, question: question2, skipped: true, user_session: user_session2) }
          let(:sessions) { Session.where(id: [session1.id, session2.id]).order(:position) }
          let(:expected_header) do
            [:user_id, :email, "#{session1.variable}.test", "#{session1.variable}.metadata.session_start", "#{session1.variable}.metadata.session_end",
             "#{session1.variable}.metadata.session_duration", "#{session1.variable}.metadata.finish_reason", "#{session2.variable}.test",
             "#{session2.variable}.metadata.session_start", "#{session2.variable}.metadata.session_end", "#{session2.variable}.metadata.session_duration",
             "#{session2.variable}.metadata.finish_reason"]
          end
          let(:expected_rows) do
            [
              [user.id, user.email, 888, user_session1.answers.first.created_at, user_session1.finished_at, '05:00:00', nil, 888,
               user_session2.answers.first.created_at, user_session2.finished_at, '06:50:40', nil]
            ]
          end

          before do
            user_session1.update!(finished_at: user_session1.answers.first.created_at + 5.hours)
            user_session2.update!(finished_at: user_session2.answers.first.created_at + 6.hours + 50.minutes + 40.seconds)
          end

          it 'correctly shows end dates & durations' do
            subject.collect
            expect(subject.header).to eq(expected_header)
            expect(subject.rows).to eq(Array(expected_rows))
          end
        end
      end

      context 'when no questions in session' do
        let(:sessions) { [session] }
        let(:intervention) { create(:intervention, user: user) }
        let(:session) { create(:session, intervention: intervention) }

        it 'shows start, end and duration columns in csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.metadata.session_start", "#{session.variable}.metadata.session_end",
                                        "#{session.variable}.metadata.session_duration", "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[user.id, user.email, user_session.created_at, nil, nil, nil]]
        end
      end

      context 'with turn on quick_exit' do
        let(:sessions) { [session] }
        let(:intervention) { create(:intervention, user: user, quick_exit: true) }
        let!(:user_session) { create(:user_session, user: user, session: session, quick_exit: true) }

        it 'shows start, end and duration columns in csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.metadata.session_start", "#{session.variable}.metadata.session_end",
                                        "#{session.variable}.metadata.session_duration", "#{session.variable}.metadata.finish_reason",
                                        "#{session.variable}.metadata.quick_exit"]
          expect(subject.rows).to eq [[user.id, user.email, user_session.created_at, nil, nil, nil, 1]]
        end
      end

      context 'when tlfb - scenario without group' do
        let!(:question_group) { create(:tlfb_group, session: session) }
        let!(:questions) { question_group.questions }
        let!(:question_body) do
          {
            'data' => [{ 'payload' =>
                          { 'substances' => [{ 'name' => 'drug', 'variable' => 'drug' }, { 'name' => 'alcohol', 'variable' => 'alcohol' }],
                            'head_question' => 'head question',
                            'question_title' => 'question title',
                            'substance_groups' => [],
                            'substance_question' => 'question',
                            'substances_with_group' => false } }]
          }
        end
        let!(:answer_body) do
          {
            'consumptions' => [
              { 'amount' => nil, 'consumed' => true, 'variable' => 'drug' },
              { 'amount' => nil, 'consumed' => false, 'variable' => 'alcohol' }
            ],
            'substances_consumed' => true
          }
        end
        let!(:question) { questions.last.update!(body: question_body) }
        let!(:day) { create(:tlfb_day, question_group: question_group, user_session: user_session) }
        let!(:consumption_result) { create(:tlfb_consumption_result, day: day, body: answer_body) }

        it 'save every variables and scores to csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.tlfb.drug_d1", "#{session.variable}.tlfb.alcohol_d1",
                                        "#{session.variable}.metadata.session_start", "#{session.variable}.metadata.session_end",
                                        "#{session.variable}.metadata.session_duration", "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[user.id, user.email, 1, 0, user_session.created_at, nil, nil, nil]]
        end

        context 'csv will be generated with default value' do
          let!(:answer_body) do
            {
              'consumptions' => [
                { 'amount' => nil, 'consumed' => true, 'variable' => 'drug' }
              ],
              'substances_consumed' => true
            }
          end

          it 'save every variables and scores to csv' do
            subject.collect
            expect(subject.header).to eq [:user_id, :email, "#{session.variable}.tlfb.drug_d1", "#{session.variable}.tlfb.alcohol_d1",
                                          "#{session.variable}.metadata.session_start", "#{session.variable}.metadata.session_end",
                                          "#{session.variable}.metadata.session_duration", "#{session.variable}.metadata.finish_reason"]
            expect(subject.rows).to eq [[user.id, user.email, 1, 0, user_session.created_at, nil, nil, nil]]
          end
        end
      end

      context 'when tlfb - scenario with group' do
        let!(:question_group) { create(:tlfb_group, session: session) }
        let!(:questions) { question_group.questions }
        let!(:question_body) do
          {
            'data' => [{ 'payload' =>
                           {
                             'substances' => [],
                             'head_question' => 'head question',
                             'question_title' => 'question title',
                             'substance_groups' => [
                               {
                                 'name' => 'Alcohol',
                                 'substances' => [
                                   {
                                     'name' => 'vodka',
                                     'unit' => 'shots',
                                     'variable' => 'vodka'
                                   },
                                   {
                                     'name' => 'wine',
                                     'unit' => 'glasses',
                                     'variable' => 'wine'
                                   }
                                 ]
                               },
                               {
                                 'name' => 'Drugs',
                                 'substances' => [
                                   {
                                     'name' => 'cacao',
                                     'unit' => 'grams',
                                     'variable' => 'cacao'
                                   }
                                 ]
                               }
                             ],
                             'substance_question' => 'question',
                             'substances_with_group' => true
                           } }]
          }
        end
        let!(:question) { questions.last.update!(body: question_body) }
        let!(:day) { create(:tlfb_day, question_group: question_group, user_session: user_session) }

        context 'with consumption result' do
          let!(:consumption_result) { create(:tlfb_consumption_result, day: day, body: answer_body) }
          let!(:answer_body) do
            {
              'consumptions' => [
                { 'amount' => 10, 'consumed' => nil, 'variable' => 'vodka' },
                { 'amount' => 3, 'consumed' => nil, 'variable' => 'wine' },
                { 'amount' => 15, 'consumed' => nil, 'variable' => 'cacao' }
              ],
              'substances_consumed' => true
            }
          end

          it 'save every variables and scores to csv' do
            subject.collect
            expect(subject.header).to eq [:user_id, :email, "#{session.variable}.tlfb.vodka_d1", "#{session.variable}.tlfb.wine_d1",
                                          "#{session.variable}.tlfb.cacao_d1", "#{session.variable}.metadata.session_start",
                                          "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                          "#{session.variable}.metadata.finish_reason"]
            expect(subject.rows).to eq [[user.id, user.email, 10, 3, 15, user_session.created_at, nil, nil, nil]]
          end

          context 'csv will be generated with default value' do
            let!(:answer_body) do
              {
                'consumptions' => [
                  { 'amount' => 10, 'consumed' => nil, 'variable' => 'vodka' },
                  { 'amount' => 3, 'consumed' => nil, 'variable' => 'wine' }
                ],
                'substances_consumed' => true
              }
            end

            it 'save every variables and scores to csv' do
              subject.collect
              expect(subject.header).to eq [:user_id, :email, "#{session.variable}.tlfb.vodka_d1", "#{session.variable}.tlfb.wine_d1",
                                            "#{session.variable}.tlfb.cacao_d1", "#{session.variable}.metadata.session_start",
                                            "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                            "#{session.variable}.metadata.finish_reason"]
              expect(subject.rows).to eq [[user.id, user.email, 10, 3, 0, user_session.created_at, nil, nil, nil]]
            end
          end
        end

        context 'without consumption result' do
          it 'generate csv without answers' do
            subject.collect
            expect(subject.header).to eq [:user_id, :email, "#{session.variable}.tlfb.vodka_d1", "#{session.variable}.tlfb.wine_d1",
                                          "#{session.variable}.tlfb.cacao_d1", "#{session.variable}.metadata.session_start",
                                          "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                          "#{session.variable}.metadata.finish_reason"]
            expect(subject.rows).to eq [[user.id, user.email, nil, nil, nil, user_session.created_at, nil, nil, nil]]
          end
        end
      end

      context 'when tlfb - simple question yes or no' do
        let!(:question_group) { create(:tlfb_group, session: session) }
        let!(:questions) { question_group.questions }
        let!(:question_body) do
          {
            'data' => [{ 'payload' =>
                           { 'head_question' => 'head question',
                             'question_title' => 'question title',
                             'substances' => [],
                             'substance_question' => 'question',
                             'substances_with_group' => false } }]
          }
        end
        let!(:answer_body) do
          {
            'consumptions' => [],
            'substances_consumed' => true
          }
        end
        let!(:question) { questions.last.update!(body: question_body) }
        let!(:day) { create(:tlfb_day, question_group: question_group, user_session: user_session) }
        let!(:consumption_result) { create(:tlfb_consumption_result, day: day, body: answer_body) }

        it 'save every variables and scores to csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.tlfb.#{question_group.title_as_variable}_d1",
                                        "#{session.variable}.metadata.session_start", "#{session.variable}.metadata.session_end",
                                        "#{session.variable}.metadata.session_duration", "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[user.id, user.email, 1, user_session.created_at, nil, nil, nil]]
        end
      end

      context 'when the session can be filled multiple time' do
        let(:session) { build(:session, :multiple_times, intervention: intervention) }
        let!(:question_body) do
          {
            'data' => [
              { 'value' => '1', 'payload' => '' },
              { 'value' => '2', 'payload' => '' }
            ],
            'variable' => { 'name' => 'test' }
          }
        end
        let!(:answer_body) do
          {
            'data' => [
              {
                'var' => 'test',
                'value' => '1'
              }
            ]
          }
        end
        let!(:question) { create(:question_single, question_group: question_group, body: question_body, position: 1) }
        let!(:answer) { create(:answer_single, question: question, body: answer_body, user_session: user_session) }

        it 'save every variables and scores to csv with the additional prefix' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.approach_number_1.test",
                                        "#{session.variable}.approach_number_1.metadata.session_start",
                                        "#{session.variable}.approach_number_1.metadata.session_end",
                                        "#{session.variable}.approach_number_1.metadata.session_duration",
                                        "#{session.variable}.approach_number_1.metadata.finish_reason"]
          expect(subject.rows).to eq [[answer.user_session.user_id, answer.user_session.user.email, '1', answer.user_session.answers.first.created_at, nil,
                                       nil, nil]]
        end

        context 'when number of attempts is empty' do
          let!(:user_session) { create(:user_session, user: user, session: session, number_of_attempts: nil) }

          it 'save every variables and scores to csv with the additional prefix' do
            subject.collect
            expect(subject.header).to eq [:user_id, :email, "#{session.variable}.approach_number_1.test",
                                          "#{session.variable}.approach_number_1.metadata.session_start",
                                          "#{session.variable}.approach_number_1.metadata.session_end",
                                          "#{session.variable}.approach_number_1.metadata.session_duration",
                                          "#{session.variable}.approach_number_1.metadata.finish_reason"]
            expect(subject.rows).to eq [[answer.user_session.user_id, answer.user_session.user.email, '1', answer.user_session.answers.first.created_at, nil,
                                         nil, nil]]
          end
        end
      end

      context 'when henry ford' do
        let!(:intervention) { create(:intervention, hfhs_access: true) }
        let!(:user) { create(:user, :confirmed, :participant, :with_hfhs_patient_detail) }
        let!(:user_session) { create(:user_session, user: user, session: question.question_group.session) }
        let!(:patient_details) { user.hfhs_patient_detail }

        context 'initial screen' do
          include_context 'with environment variables', { 'EHR_CSV_PREFIX' => 'henry_ford_health' }

          let!(:question) { create(:question_henry_ford_initial_screen, question_group: question_group) }
          let!(:answer) { create(:answer_henry_ford_initial, question: question, user_session: user_session) }

          it 'save header and the value to csv' do
            subject.collect
            expect(subject.header).to include(:user_id, :email, 'henry_ford_health.patient_id', 'henry_ford_health.first_name', 'henry_ford_health.last_name',
                                              'henry_ford_health.gender', 'henry_ford_health.date_of_birth', 'henry_ford_health.zip_code',
                                              'henry_ford_health.phone_number', 'henry_ford_health.phone_type',
                                              'henry_ford_health.provided_first_name', 'henry_ford_health.provided_last_name',
                                              'henry_ford_health.provided_sex', 'henry_ford_health.provided_dob', 'henry_ford_health.provided_zip',
                                              'henry_ford_health.phone_number', 'henry_ford_health.phone_type',
                                              "#{session.variable}.metadata.session_start", "#{session.variable}.metadata.session_end",
                                              "#{session.variable}.metadata.session_duration", "#{session.variable}.metadata.finish_reason")

            expect(subject.rows.first).to include(user.id, user.email, patient_details.patient_id, patient_details.first_name, patient_details.last_name,
                                                  patient_details.dob, patient_details.sex, patient_details.zip_code, patient_details.phone_number,
                                                  patient_details.phone_type, patient_details.first_name, patient_details.last_name,
                                                  patient_details.dob, patient_details.sex, patient_details.zip_code, patient_details.phone_number,
                                                  patient_details.phone_type, user_session.answers.first.created_at, nil, nil)
          end

          context 'unfinished user_session - without assigned hfhs_user_detail' do
            let!(:user) { create(:user, :confirmed, :participant) }

            it 'save header and nil value to csv' do
              subject.collect
              expect(subject.header).to include(:user_id, :email, 'henry_ford_health.patient_id', 'henry_ford_health.first_name', 'henry_ford_health.last_name',
                                                'henry_ford_health.gender', 'henry_ford_health.date_of_birth', 'henry_ford_health.zip_code',
                                                'henry_ford_health.provided_first_name', 'henry_ford_health.provided_last_name',
                                                'henry_ford_health.provided_sex', 'henry_ford_health.provided_dob', 'henry_ford_health.provided_zip',
                                                'henry_ford_health.phone_number', 'henry_ford_health.phone_type',
                                                "#{session.variable}.metadata.session_start", "#{session.variable}.metadata.session_end",
                                                "#{session.variable}.metadata.session_duration", "#{session.variable}.metadata.finish_reason")

              expect(subject.rows.first).to include(user.id, user.email, nil, nil, nil,
                                                    nil, nil, nil, nil, nil, nil, nil, nil, nil, user_session.answers.first.created_at, nil, nil)
            end
          end
        end

        context 'initial screen without a configured CSV prefix' do
          include_context 'with environment variables', { 'EHR_CSV_PREFIX' => '' }

          let!(:question) { create(:question_henry_ford_initial_screen, question_group: question_group) }
          let!(:answer) { create(:answer_henry_ford_initial, question: question, user_session: user_session) }

          it 'names the patient-detail columns with the generic prefix and fills them' do
            subject.collect

            expect(subject.header).to include('ehr_patient.patient_id', 'ehr_patient.first_name', 'ehr_patient.last_name', 'ehr_patient.gender',
                                              'ehr_patient.date_of_birth', 'ehr_patient.zip_code', 'ehr_patient.phone_number',
                                              'ehr_patient.phone_type', 'ehr_patient.provided_first_name')
            expect(subject.header.grep(/henry_ford_health/)).to be_empty

            row = subject.rows.first
            expect(row[subject.header.index('ehr_patient.patient_id')]).to eq(patient_details.patient_id)
            expect(row[subject.header.index('ehr_patient.last_name')]).to eq(patient_details.last_name)
            expect(row[subject.header.index('ehr_patient.zip_code')]).to eq(patient_details.zip_code)
          end
        end

        context 'question' do
          let!(:question_body) do
            {
              'data' => [
                { 'value' => '1', 'payload' => '', 'hfh_value' => '' },
                { 'value' => '2', 'payload' => '', 'hfh_value' => '' }
              ],
              'variable' => { 'name' => 'test_hf' }
            }
          end
          let!(:answer_body) do
            {
              'data' => [
                {
                  'var' => 'test_hf',
                  'value' => '1'
                }
              ]
            }
          end
          let!(:question) { create(:question_henry_ford, question_group: question_group, body: question_body, position: 1) }
          let!(:answer) { create(:answer_henry_ford, question: question, body: answer_body, user_session: user_session) }

          it 'save every variables and scores to csv' do
            subject.collect
            expect(subject.header).to eq [:user_id, :email, "#{session.variable}.test_hf", "#{session.variable}.metadata.session_start",
                                          "#{session.variable}.metadata.session_end", "#{session.variable}.metadata.session_duration",
                                          "#{session.variable}.metadata.finish_reason"]
            expect(subject.rows).to eq [[answer.user_session.user_id, answer.user_session.user.email, '1', answer.user_session.answers.first.created_at, nil,
                                         nil, nil]]
          end
        end
      end

      context 'when predefined participants are present' do
        let(:predefined_user_parameter) { create(:predefined_user_parameter, intervention: intervention) }
        let(:user) { predefined_user_parameter.user }

        it 'save additional headers and value to file' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, 'predefined_participant.first_name', 'predefined_participant.last_name',
                                        'predefined_participant.external_id', 'predefined_participant.full_number',
                                        "#{session.variable}.metadata.session_start",
                                        "#{session.variable}.metadata.session_end",
                                        "#{session.variable}.metadata.session_duration",
                                        "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[user.id, user.email, user.first_name, user.last_name, user.external_id, user.full_number, user_session.created_at, nil,
                                       nil, nil]]
        end
      end

      context 'user_sessions are in order' do
        let!(:user_session) { create(:user_session, session: session, created_at: 2.days.ago) }
        let!(:user_session2) { create(:user_session, session: session, created_at: 1.day.ago) }
        let!(:user_session3) { create(:user_session, session: session, created_at: 5.days.ago) }

        it 'save every variables and scores to csv' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, "#{session.variable}.metadata.session_start", "#{session.variable}.metadata.session_end",
                                        "#{session.variable}.metadata.session_duration", "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[user_session3.user_id, user_session3.user.email, user_session3.created_at, nil, nil, nil],
                                      [user_session.user_id, user_session.user.email, user_session.created_at, nil, nil, nil],
                                      [user_session2.user_id, user_session2.user.email, user_session2.created_at, nil, nil, nil]]
        end
      end
    end

    context 'when session is Session::Sms' do
      let!(:intervention) { create(:intervention) }
      let(:session) { create(:sms_session, intervention: intervention) }
      let!(:user_session) { create(:sms_user_session, user: user, session: session) }
      let!(:question_group) { create(:sms_question_group, session: session, position: 1) }

      context 'when single question with single attempt' do
        let!(:question_body) do
          {
            'data' => [
              { 'value' => '1', 'payload' => 'Option 1' },
              { 'value' => '2', 'payload' => 'Option 2' }
            ],
            'variable' => { 'name' => 'sms_test' }
          }
        end
        let!(:answer_body) do
          {
            'data' => [
              {
                'var' => 'sms_test',
                'value' => '1'
              }
            ]
          }
        end
        let!(:question) { create(:question_sms, question_group: question_group, body: question_body, position: 1) }
        let!(:answer) { create(:answer_sms, question: question, body: answer_body, user_session: user_session) }

        it 'save variables and metadata to csv without approach_number prefix' do
          subject.collect
          expect(subject.header).to eq [:user_id, :email, 'sms_participant.phone_number', "#{session.variable}.sms_test",
                                        "#{session.variable}.metadata.session_start", "#{session.variable}.metadata.session_end",
                                        "#{session.variable}.metadata.session_duration", "#{session.variable}.metadata.finish_reason"]
          expect(subject.rows).to eq [[answer.user_session.user_id, answer.user_session.user.email, nil, '1', answer.user_session.answers.first.created_at, nil,
                                       nil, nil]]
        end
      end

      context 'when multiple attempts for same question' do
        let!(:question_body) do
          {
            'data' => [
              { 'value' => '1', 'payload' => 'Option 1' },
              { 'value' => '2', 'payload' => 'Option 2' }
            ],
            'variable' => { 'name' => 'sms_test' }
          }
        end
        let!(:answer1_body) do
          {
            'data' => [
              {
                'var' => 'sms_test',
                'value' => '1'
              }
            ]
          }
        end
        let!(:answer2_body) do
          {
            'data' => [
              {
                'var' => 'sms_test',
                'value' => '2'
              }
            ]
          }
        end
        let!(:question) { create(:question_sms, question_group: question_group, body: question_body, position: 1) }
        let!(:answer1) { create(:answer_sms, question: question, body: answer1_body, user_session: user_session, created_at: 1.hour.ago) }
        let!(:answer2) { create(:answer_sms, question: question, body: answer2_body, user_session: user_session, created_at: 30.minutes.ago) }

        it 'saves variables with approach_number prefix when multiple attempts exist' do
          subject.collect
          p subject.header
          p subject.rows
          expect(subject.header).to eq [:user_id, :email, 'sms_participant.phone_number', "#{session.variable}.approach_number_1.sms_test",
                                        "#{session.variable}.approach_number_1.metadata.session_start",
                                        "#{session.variable}.approach_number_1.metadata.session_end",
                                        "#{session.variable}.approach_number_1.metadata.session_duration",
                                        "#{session.variable}.approach_number_1.metadata.finish_reason",
                                        "#{session.variable}.approach_number_2.sms_test",
                                        "#{session.variable}.approach_number_2.metadata.session_start",
                                        "#{session.variable}.approach_number_2.metadata.session_end",
                                        "#{session.variable}.approach_number_2.metadata.session_duration",
                                        "#{session.variable}.approach_number_2.metadata.finish_reason"]
          expect(subject.rows).to eq [[user_session.user_id, user_session.user.email, nil, '1', nil, nil, nil, nil, '2', answer1.created_at, nil, nil, nil]]
        end

        it 'correctly assigns attempt numbers starting from 1, not 0' do
          subject.collect
          expect(subject.header).to include("#{session.variable}.approach_number_1.sms_test")
          expect(subject.header).to include("#{session.variable}.approach_number_2.sms_test")
          expect(subject.header).not_to include("#{session.variable}.approach_number_0.sms_test")
        end
      end

      context 'when multiple users with different attempt counts' do
        let!(:user2) { create(:user, :confirmed, :admin) }
        let!(:user_session2) { create(:sms_user_session, user: user2, session: session) }
        let!(:question_body) do
          {
            'data' => [
              { 'value' => '1', 'payload' => 'Option 1' }
            ],
            'variable' => { 'name' => 'sms_test' }
          }
        end
        let!(:question) { create(:question_sms, question_group: question_group, body: question_body, position: 1) }
        let!(:user1_answer1) do
          create(:answer_sms, question: question, body: { 'data' => [{ 'var' => 'sms_test', 'value' => '1' }] }, user_session: user_session,
                              created_at: 2.hours.ago)
        end
        let!(:user1_answer2) do
          create(:answer_sms, question: question, body: { 'data' => [{ 'var' => 'sms_test', 'value' => '1' }] }, user_session: user_session,
                              created_at: 1.hour.ago)
        end
        let!(:user2_answer1) do
          create(:answer_sms, question: question, body: { 'data' => [{ 'var' => 'sms_test', 'value' => '1' }] }, user_session: user_session2,
                              created_at: 30.minutes.ago)
        end

        it 'generates headers based on maximum attempts across all users' do
          subject.collect
          expect(subject.header).to include("#{session.variable}.approach_number_1.sms_test")
          expect(subject.header).to include("#{session.variable}.approach_number_2.sms_test")
          expect(subject.rows.length).to eq(2)

          attempt1_index = subject.header.index("#{session.variable}.approach_number_1.sms_test")
          attempt2_index = subject.header.index("#{session.variable}.approach_number_2.sms_test")

          user1_row = subject.rows.find { |row| row[0] == user.id }
          expect(user1_row[attempt1_index]).to eq('1')
          expect(user1_row[attempt2_index]).to eq('1')

          user2_row = subject.rows.find { |row| row[0] == user2.id }
          expect(user2_row[attempt1_index]).to eq('1')
          expect(user2_row[attempt2_index]).to be_nil
        end
      end

      context 'when mixed session types in intervention' do
        let!(:classic_session) { create(:session, intervention: intervention, position: 2) }
        let!(:classic_question_group) { create(:question_group_plain, session: classic_session) }
        let!(:classic_question_body) do
          {
            'data' => [
              { 'value' => '1', 'payload' => '' },
              { 'value' => '2', 'payload' => '' }
            ],
            'variable' => { 'name' => 'classic_test' }
          }
        end
        let!(:classic_question) { create(:question_single, question_group: classic_question_group, body: classic_question_body, position: 1) }
        let!(:classic_user_session) { create(:user_session, user: user, session: classic_session) }
        let!(:classic_answer) do
          create(:answer_single, question: classic_question, body: { 'data' => [{ 'var' => 'classic_test', 'value' => '1' }] },
                                 user_session: classic_user_session)
        end

        # SMS session setup
        let!(:sms_question_body) do
          {
            'data' => [
              { 'value' => '1', 'payload' => 'Option 1' }
            ],
            'variable' => { 'name' => 'sms_test' }
          }
        end
        let!(:sms_question) { create(:question_sms, question_group: question_group, body: sms_question_body, position: 1) }
        let!(:sms_answer) do
          create(:answer_sms, question: sms_question, body: { 'data' => [{ 'var' => 'sms_test', 'value' => '1' }] }, user_session: user_session)
        end

        it 'correctly handles both session types in same CSV' do
          subject.collect
          expect(subject.header).to include("#{session.variable}.sms_test") # SMS session variable
          expect(subject.header).to include("#{classic_session.variable}.classic_test") # Classic session variable

          expect(subject.header).to include("#{session.variable}.metadata.session_start")
          expect(subject.header).to include("#{classic_session.variable}.metadata.session_start")

          expect(subject.rows.length).to eq(1)
          expect(subject.rows.first[0]).to eq(user.id)
        end
      end
    end

    describe 'private methods' do
      let!(:intervention) { create(:intervention) }
      let(:sms_session) { create(:sms_session, intervention: intervention) }
      let(:classic_session) { create(:session, intervention: intervention, multiple_fill: true) }
      let(:classic_session_no_fill) { create(:session, intervention: intervention, multiple_fill: false) }
      let!(:sms_user_session) { create(:sms_user_session, user: user, session: sms_session) }
      let!(:classic_user_session) { create(:user_session, user: user, session: classic_session, number_of_attempts: 2) }
      let!(:question_group) { create(:sms_question_group, session: sms_session, position: 1) }
      let!(:question) do
        create(:question_sms, question_group: question_group,
                              body: { 'data' => [{ 'value' => '1', 'payload' => 'Option 1' }], 'variable' => { 'name' => 'test' } },
                              position: 1)
      end

      describe '#multiple_fill_indicator_for' do
        context 'when session is Session::Sms' do
          context 'with single attempt' do
            let!(:answer) { create(:answer_sms, question: question, body: { 'data' => [{ 'var' => 'test', 'value' => '1' }] }, user_session: sms_user_session) }

            it 'returns false when only one attempt exists' do
              subject.collect
              expect(subject.send(:multiple_fill_indicator_for, sms_session)).to be(false)
            end
          end

          context 'with multiple attempts' do
            let!(:answer1) do
              create(:answer_sms, question: question, body: { 'data' => [{ 'var' => 'test', 'value' => '1' }] }, user_session: sms_user_session,
                                  created_at: 2.hours.ago)
            end
            let!(:answer2) do
              create(:answer_sms, question: question, body: { 'data' => [{ 'var' => 'test', 'value' => '2' }] }, user_session: sms_user_session,
                                  created_at: 1.hour.ago)
            end

            it 'returns true when multiple attempts exist' do
              subject.collect
              expect(subject.send(:multiple_fill_indicator_for, sms_session)).to be(true)
            end
          end
        end

        context 'when session is Session::Classic' do
          it 'returns the value of session.multiple_fill when true' do
            subject.collect
            expect(subject.send(:multiple_fill_indicator_for, classic_session)).to be(true)
          end

          it 'returns the value of session.multiple_fill when false' do
            subject.collect
            expect(subject.send(:multiple_fill_indicator_for, classic_session_no_fill)).to be(false)
          end
        end
      end

      describe '#calculate_number_of_attempts_for' do
        context 'when user_session is for Session::Sms' do
          let!(:answer1) do
            create(:answer_sms, question: question, body: { 'data' => [{ 'var' => 'test', 'value' => '1' }] }, user_session: sms_user_session,
                                created_at: 2.hours.ago)
          end
          let!(:answer2) do
            create(:answer_sms, question: question, body: { 'data' => [{ 'var' => 'test', 'value' => '2' }] }, user_session: sms_user_session,
                                created_at: 1.hour.ago)
          end

          it 'calculates attempts based on answer count, not number_of_attempts attribute' do
            subject.collect
            expect(subject.send(:calculate_number_of_attempts_for, sms_user_session)).to eq(2)
          end
        end

        context 'when user_session is for Session::Classic' do
          it 'returns the number_of_attempts attribute value' do
            subject.collect
            expect(subject.send(:calculate_number_of_attempts_for, classic_user_session)).to eq(2)
          end
        end
      end

      describe '#calculate_answer_attempt' do
        context 'when answer belongs to Session::Sms' do
          let!(:answer1) do
            create(:answer_sms, question: question, body: { 'data' => [{ 'var' => 'test', 'value' => '1' }] }, user_session: sms_user_session,
                                created_at: 3.hours.ago)
          end
          let!(:answer2) do
            create(:answer_sms, question: question, body: { 'data' => [{ 'var' => 'test', 'value' => '2' }] }, user_session: sms_user_session,
                                created_at: 2.hours.ago)
          end
          let!(:answer3) do
            create(:answer_sms, question: question, body: { 'data' => [{ 'var' => 'test', 'value' => '3' }] }, user_session: sms_user_session,
                                created_at: 1.hour.ago)
          end

          it 'calculates attempt number based on created_at order starting from 1' do
            subject.collect
            user_session_answers = sms_user_session.answers

            expect(subject.send(:calculate_answer_attempt, answer1, user_session_answers)).to eq(1)
            expect(subject.send(:calculate_answer_attempt, answer2, user_session_answers)).to eq(2)
            expect(subject.send(:calculate_answer_attempt, answer3, user_session_answers)).to eq(3)
          end

          it 'handles answers in non-sequential creation order' do
            subject.collect
            # Even if we fetch them out of order, they should be numbered by created_at
            user_session_answers = sms_user_session.answers

            expect(subject.send(:calculate_answer_attempt, answer3, user_session_answers)).to eq(3)
            expect(subject.send(:calculate_answer_attempt, answer1, user_session_answers)).to eq(1)
            expect(subject.send(:calculate_answer_attempt, answer2, user_session_answers)).to eq(2)
          end
        end

        context 'when answer belongs to Session::Classic' do
          let!(:classic_question_group) { create(:question_group_plain, session: classic_session) }
          let!(:classic_question) do
            create(:question_single, question_group: classic_question_group,
                                     body: { 'data' => [{ 'value' => '1', 'payload' => '' }], 'variable' => { 'name' => 'classic_test' } }, position: 1)
          end
          let!(:classic_answer) do
            create(:answer_single, question: classic_question, body: { 'data' => [{ 'var' => 'classic_test', 'value' => '1' }] },
                                   user_session: classic_user_session)
          end

          it 'returns the user_session number_of_attempts attribute' do
            subject.collect
            user_session_answers = classic_user_session.answers

            expect(subject.send(:calculate_answer_attempt, classic_answer, user_session_answers)).to eq(2)
          end
        end
      end

      describe '#number_of_attempts' do
        context 'when session is Session::Sms' do
          context 'with single attempt per question' do
            let!(:answer) { create(:answer_sms, question: question, body: { 'data' => [{ 'var' => 'test', 'value' => '1' }] }, user_session: sms_user_session) }

            it 'returns 1' do
              subject.collect
              expect(subject.send(:number_of_attempts, sms_session)).to eq(1)
            end
          end

          context 'with multiple attempts per question' do
            let!(:answer1) do
              create(:answer_sms, question: question, body: { 'data' => [{ 'var' => 'test', 'value' => '1' }] }, user_session: sms_user_session,
                                  created_at: 2.hours.ago)
            end
            let!(:answer2) do
              create(:answer_sms, question: question, body: { 'data' => [{ 'var' => 'test', 'value' => '2' }] }, user_session: sms_user_session,
                                  created_at: 1.hour.ago)
            end
            let!(:answer3) do
              create(:answer_sms, question: question, body: { 'data' => [{ 'var' => 'test', 'value' => '3' }] }, user_session: sms_user_session,
                                  created_at: 30.minutes.ago)
            end

            it 'returns the maximum number of answers per question' do
              subject.collect
              expect(subject.send(:number_of_attempts, sms_session)).to eq(3)
            end
          end

          context 'with multiple questions and different attempt counts' do
            let!(:question2) do
              create(:question_sms, question_group: question_group,
                                    body: { 'data' => [{ 'value' => '1', 'payload' => 'Option 1' }], 'variable' => { 'name' => 'test2' } },
                                    position: 2)
            end
            let!(:answer1_q1) do
              create(:answer_sms, question: question,
                                  body: { 'data' => [{ 'var' => 'test', 'value' => '1' }] }, user_session: sms_user_session,
                                  created_at: 3.hours.ago)
            end
            let!(:answer2_q1) do
              create(:answer_sms, question: question,
                                  body: { 'data' => [{ 'var' => 'test', 'value' => '2' }] }, user_session: sms_user_session,
                                  created_at: 2.hours.ago)
            end
            let!(:answer1_q2) do
              create(:answer_sms, question: question2,
                                  body: { 'data' => [{ 'var' => 'test2', 'value' => '1' }] }, user_session: sms_user_session,
                                  created_at: 1.hour.ago)
            end

            it 'returns the maximum attempt count across all questions' do
              subject.collect
              expect(subject.send(:number_of_attempts, sms_session)).to eq(2)
            end
          end

          context 'with no user sessions' do
            let(:empty_sms_session) { create(:sms_session, intervention: intervention) }

            it 'returns 1 as default' do
              subject.collect
              expect(subject.send(:number_of_attempts, empty_sms_session)).to eq(1)
            end
          end
        end

        context 'when session is Session::Classic' do
          context 'with single user session' do
            it 'returns the maximum number_of_attempts from user_sessions' do
              subject.collect
              expect(subject.send(:number_of_attempts, classic_session)).to eq(2)
            end
          end

          context 'with multiple user sessions with different attempt numbers' do
            let!(:user2) { create(:user, :confirmed, :admin) }
            let!(:classic_user_session2) { create(:user_session, user: user2, session: classic_session, number_of_attempts: 5) }

            it 'returns the highest number_of_attempts' do
              subject.collect
              expect(subject.send(:number_of_attempts, classic_session)).to eq(5)
            end
          end

          context 'with no user sessions' do
            let(:empty_classic_session) { create(:session, intervention: intervention) }

            it 'returns 1 as default' do
              subject.collect
              expect(subject.send(:number_of_attempts, empty_classic_session)).to eq(1)
            end
          end
        end
      end
    end

    describe 'SMS phone number tracking' do
      context 'when intervention contains SMS session' do
        subject { described_class.new(intervention.sessions, nil) }

        let!(:intervention) { create(:intervention) }
        let(:sms_session) { create(:sms_session, intervention: intervention) }
        let!(:sms_user_session) do
          create(:sms_user_session, user: user, session: sms_session,
                                    sms_phone_prefix: '+1',
                                    sms_phone_number: '5551234567')
        end

        it 'includes sms_participant.phone_number header' do
          subject.collect
          expect(subject.header).to include('sms_participant.phone_number')
        end

        it 'populates phone number in the row data' do
          subject.collect
          phone_index = subject.header.index('sms_participant.phone_number')
          expect(subject.rows.first[phone_index]).to eq('+15551234567')
        end
      end

      context 'when intervention contains only classic sessions' do
        subject { described_class.new(intervention.sessions, nil) }

        let!(:intervention) { create(:intervention) }
        let(:classic_session) { create(:session, intervention: intervention) }
        let!(:classic_user_session) { create(:user_session, user: user, session: classic_session) }

        it 'does not include sms_participant.phone_number header' do
          subject.collect
          expect(subject.header).not_to include('sms_participant.phone_number')
        end
      end

      context 'when SMS user session has no phone data' do
        subject { described_class.new(intervention.sessions, nil) }

        let!(:intervention) { create(:intervention) }
        let(:sms_session) { create(:sms_session, intervention: intervention) }
        let!(:sms_user_session) do
          create(:sms_user_session, user: user, session: sms_session,
                                    sms_phone_prefix: nil,
                                    sms_phone_number: nil)
        end

        it 'includes the header but has nil value' do
          subject.collect
          expect(subject.header).to include('sms_participant.phone_number')
          phone_index = subject.header.index('sms_participant.phone_number')
          expect(subject.rows.first[phone_index]).to be_nil
        end
      end

      context 'when user has multiple SMS sessions with phone data' do
        subject { described_class.new(intervention.sessions, nil) }

        let!(:intervention) { create(:intervention) }
        let(:sms_session1) { create(:sms_session, intervention: intervention, position: 1) }
        let(:sms_session2) { create(:sms_session, intervention: intervention, position: 2) }
        let!(:sms_user_session1) do
          create(:sms_user_session, user: user, session: sms_session1,
                                    sms_phone_prefix: '+1',
                                    sms_phone_number: '5551234567')
        end
        let!(:sms_user_session2) do
          create(:sms_user_session, user: user, session: sms_session2,
                                    sms_phone_prefix: '+1',
                                    sms_phone_number: '5559876543')
        end

        it 'uses phone number from first SMS session with phone data' do
          subject.collect
          phone_index = subject.header.index('sms_participant.phone_number')
          # Should use the first non-nil phone number found
          expect(subject.rows.first[phone_index]).to eq('+15551234567')
        end
      end

      context 'when intervention has mixed session types' do
        subject { described_class.new(intervention.sessions, nil) }

        let!(:intervention) { create(:intervention) }
        let(:classic_session) { create(:session, intervention: intervention, position: 1) }
        let(:sms_session) { create(:sms_session, intervention: intervention, position: 2) }
        let!(:classic_user_session) { create(:user_session, user: user, session: classic_session) }
        let!(:sms_user_session) do
          create(:sms_user_session, user: user, session: sms_session,
                                    sms_phone_prefix: '+48',
                                    sms_phone_number: '555777888')
        end

        it 'includes sms_participant.phone_number header' do
          subject.collect
          expect(subject.header).to include('sms_participant.phone_number')
        end

        it 'correctly populates phone data from SMS session' do
          subject.collect
          phone_index = subject.header.index('sms_participant.phone_number')
          expect(subject.rows.first[phone_index]).to eq('+48555777888')
        end
      end
    end
  end

  describe 'sms link click tracking columns' do
    subject(:harvester) { described_class.new(intervention.sessions, nil) }

    let(:intervention) { create(:intervention) }
    let(:session) { create(:session, intervention: intervention) }
    let(:sms_plan) { create(:sms_plan, session: session) }
    let!(:sms_link) { create(:sms_link, sms_plan: sms_plan, session: session, variable: 'canary_link', url: 'https://example.test/canary-target') }
    let!(:user_session) { create(:user_session, user: user, session: session) }

    def collected
      @collected ||= harvester.collect
    end

    def index_ending_with(suffix)
      collected.header.index { |column| column.to_s.end_with?(suffix) }
    end

    def value_ending_with(suffix)
      collected.rows.first[index_ending_with(suffix)]
    end

    context 'when the participant entered the link twice' do
      let!(:sms_links_user) do
        create(:sms_links_user, sms_link: sms_link, user: user,
                                entered_timestamps: ['2026-10-30 12:00:00 UTC', '2026-10-30 13:00:00 UTC'])
      end

      it 'adds a timestamps and a totalclicks column for the link' do
        expect([index_ending_with('sms_messaging_1.link_canary_link.timestamps'),
                index_ending_with('sms_messaging_1.link_canary_link.totalclicks')]).to all(be_present)
      end

      it 'exports every entry separated by a pipe' do
        expect(value_ending_with('sms_messaging_1.link_canary_link.timestamps'))
          .to eq('2026-10-30 12:00:00 UTC | 2026-10-30 13:00:00 UTC')
      end

      it 'exports the number of entries' do
        expect(value_ending_with('sms_messaging_1.link_canary_link.totalclicks')).to eq(2)
      end
    end

    context 'when the participant never entered the link' do
      let!(:sms_links_user) { create(:sms_links_user, sms_link: sms_link, user: user) }

      it 'exports an empty timestamps cell' do
        expect(value_ending_with('sms_messaging_1.link_canary_link.timestamps')).to eq('')
      end

      it 'exports zero clicks' do
        expect(value_ending_with('sms_messaging_1.link_canary_link.totalclicks')).to eq(0)
      end
    end

    context 'when the link was sent by an SMS campaign instead of a session SMS plan' do
      let(:intervention) { create(:intervention, :published) }
      let(:campaign) { create(:pdp_sms_campaign, intervention: intervention, created_at: 2.days.ago) }
      let!(:campaign_link) { create(:pdp_campaign_sms_link, campaign: campaign, variable: 'canary_link') }

      let!(:campaign_row) do
        create(:sms_links_user, sms_link: campaign_link, user: user,
                                entered_timestamps: ['2026-10-30 12:00:00 UTC', '2026-10-30 13:00:00 UTC'])
      end

      it 'adds the columns next to the participant columns, without a session prefix' do
        expect(collected.header).to include('sms_campaign_1.link_canary_link.timestamps', 'sms_campaign_1.link_canary_link.totalclicks')
      end

      it 'exports every entry separated by a pipe' do
        expect(value_ending_with('sms_campaign_1.link_canary_link.timestamps'))
          .to eq('2026-10-30 12:00:00 UTC | 2026-10-30 13:00:00 UTC')
      end

      it 'exports the number of entries' do
        expect(value_ending_with('sms_campaign_1.link_canary_link.totalclicks')).to eq(2)
      end

      it 'does not attribute another participant entry to this participant' do
        other_user = create(:user, :confirmed)
        create(:sms_links_user, sms_link: campaign_link, user: other_user, entered_timestamps: ['2026-10-30 14:00:00 UTC'])
        expect(value_ending_with('sms_campaign_1.link_canary_link.totalclicks')).to eq(2)
      end

      context 'when a reminder campaign carries its own link' do
        let(:reminder) { create(:pdp_sms_campaign, intervention: intervention, kind: 'manual_reminder', created_at: 1.day.ago) }
        let!(:reminder_link) { create(:pdp_campaign_sms_link, campaign: reminder, variable: 'canary_link') }

        let!(:reminder_row) do
          create(:sms_links_user, sms_link: reminder_link, user: user, entered_timestamps: ['2026-10-31 09:00:00 UTC'])
        end

        it 'numbers the campaigns by creation order' do
          expect(collected.header).to include('sms_campaign_1.link_canary_link.timestamps', 'sms_campaign_2.link_canary_link.timestamps')
        end

        it 'keeps the entries of the invitation and of the reminder in separate columns' do
          expect([value_ending_with('sms_campaign_1.link_canary_link.timestamps'),
                  value_ending_with('sms_campaign_2.link_canary_link.timestamps')])
            .to eq(['2026-10-30 12:00:00 UTC | 2026-10-30 13:00:00 UTC', '2026-10-31 09:00:00 UTC'])
        end

        it 'counts each campaign on its own' do
          expect([value_ending_with('sms_campaign_1.link_canary_link.totalclicks'),
                  value_ending_with('sms_campaign_2.link_canary_link.totalclicks')]).to eq([2, 1])
        end
      end
    end

    context 'with many participants' do
      let(:campaign) { create(:pdp_sms_campaign, intervention: create(:intervention, :published)) }

      def queries_during
        queries = []
        sub = ActiveSupport::Notifications.subscribe('sql.active_record') do |_, _, _, _, payload|
          next if payload[:cached] || %w[SCHEMA TRANSACTION].include?(payload[:name])

          queries << payload[:sql]
        end
        yield
        queries
      ensure
        ActiveSupport::Notifications.unsubscribe(sub)
      end

      def export_with(participant_count)
        world = create(:intervention, :published)
        world_session = create(:session, intervention: world)
        plan = create(:sms_plan, session: world_session)
        plan_link = create(:sms_link, sms_plan: plan, session: world_session, variable: 'plan_canary', url: 'https://example.test/plan')
        world_campaign = create(:pdp_sms_campaign, intervention: world)
        campaign_link = create(:pdp_campaign_sms_link, campaign: world_campaign, variable: 'campaign_canary')

        participant_count.times do
          participant = create(:user, :confirmed)
          create(:user_session, user: participant, session: world_session)
          [plan_link, campaign_link].each do |link|
            create(:sms_links_user, sms_link: link, user: participant, entered_timestamps: ['2026-10-30 12:00:00 UTC'])
          end
        end

        queries_during { described_class.new(world.sessions, nil).collect }
      end

      it 'reads every click from one query no matter how many participants are exported' do
        small = export_with(2).grep(/sms_links_users/).size
        large = export_with(6).grep(/sms_links_users/).size

        expect([small, large]).to eq([1, 1])
      end

      it 'does not read the sms links once per participant' do
        small = export_with(2).grep(/FROM "sms_links"/).size
        large = export_with(6).grep(/FROM "sms_links"/).size

        expect(large).to eq(small)
      end

      it 'preloads the answers instead of querying them per participant' do
        small = export_with(2).grep(/FROM "answers"/).size
        large = export_with(6).grep(/FROM "answers"/).size

        expect(large).to eq(small)
      end
    end

    context 'when the intervention has no SMS campaign' do
      it 'adds no campaign columns' do
        expect(collected.header.grep(/\Asms_campaign_/)).to be_empty
      end
    end

    context 'when another participant entered the same link' do
      let(:other_user) { create(:user, :confirmed) }

      let!(:other_row) do
        create(:sms_links_user, sms_link: sms_link, user: other_user, entered_timestamps: ['2026-10-30 12:00:00 UTC'])
      end

      it 'does not attribute the other entry to this participant' do
        expect(value_ending_with('sms_messaging_1.link_canary_link.totalclicks')).to eq(0)
      end
    end
  end
end
