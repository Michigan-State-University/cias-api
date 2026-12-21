# frozen_string_literal: true

RSpec.describe UserSessionJobs::ScheduleDailyMessagesJob, type: :job do
  subject { described_class.perform_now(user_session.id) }

  before do
    ActiveJob::Base.queue_adapter = :test
    allow_any_instance_of(Communication::Sms).to receive(:send_message).and_return(
      {
        status: 200
      }
    )
  end

  describe '#perform_later' do
    let!(:user) { create(:user, :with_phone) }
    let!(:intervention) { create(:intervention, :published) }
    let!(:sms_code) { build(:sms_code, sms_code: 'SMS_CODE_1') }
    let!(:session) { create(:sms_session, sms_codes: [sms_code], intervention: intervention, question_group_initial: question_group_initial) }
    let!(:user_intervention) { create(:user_intervention, user: user, intervention: intervention) }
    let!(:user_session) { create(:sms_user_session, user: user, session: session, user_intervention: user_intervention) }
    let!(:next_week_date) { Date.current + 1.week }
    let!(:year) { next_week_date.cwyear }
    let!(:week) { next_week_date.cweek }
    let(:week_day) { ->(day) { (next_week_date.beginning_of_week + (day - 1).days).to_datetime } }

    context 'when user_session is already finished' do
      let!(:question_group_initial) do
        build(:question_group_initial,
              formulas: [],
              sms_schedule: {
                day_of_period: ['1'],
                questions_per_day: 1,
                time: {
                  exact: '8:00 AM'
                }
              })
      end

      before do
        user_session.update(finished_at: 1.day.ago)
      end

      it 'returns early without scheduling any jobs' do
        expect { subject }.not_to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
      end
    end

    context 'when only one question group is created without any formulas and one question per day' do
      let!(:question_group_initial) do
        build(:question_group_initial,
              formulas: [],
              sms_schedule: {
                day_of_period: ['1'],
                questions_per_day: 1,
                time: {
                  exact: '8:00 AM'
                }
              })
      end

      context 'when only one question is created' do
        let!(:question_sms_information) { create(:question_sms_information, question_group: question_group_initial) }

        context 'when today is desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'schedules sms sending job' do
            travel_to week_day.call(1).change({ hour: 7 }) do
              expect { subject }.to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end

        context 'when today is NOT desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'does not schedule sms sending job' do
            travel_to week_day.call(2) do
              expect { subject }.not_to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end
      end

      context 'when multiple questions are created' do
        let!(:question_sms_information) { create(:question_sms_information, question_group: question_group_initial) }
        let!(:question_sms_information2) { create(:question_sms_information, question_group: question_group_initial) }
        let!(:question_sms_information3) { create(:question_sms_information, question_group: question_group_initial) }

        context 'when today is desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'schedules sms sending job' do
            travel_to week_day.call(1).change({ hour: 7 }) do
              expect { subject }.to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end

        context 'when today is NOT desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'does not schedule sms sending job' do
            travel_to week_day.call(2) do
              expect { subject }.not_to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end
      end
    end

    context 'when only one question group is created without any formulas and two questions per day' do
      let!(:question_group_initial) do
        build(:question_group_initial,
              formulas: [],
              sms_schedule: {
                day_of_period: ['1'],
                questions_per_day: 2,
                time: {
                  exact: '8:00 AM'
                }
              })
      end

      context 'when only one question is created' do
        let!(:question_sms_information) { create(:question_sms_information, question_group: question_group_initial) }

        context 'when today is desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'schedules sms sending job' do
            travel_to week_day.call(1).change({ hour: 7 }) do
              expect { subject }.to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob).at_least(2).times
            end
          end
        end

        context 'when today is NOT desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'does not schedule sms sending job' do
            travel_to week_day.call(2) do
              expect { subject }.not_to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end
      end

      context 'when multiple SmsInformation questions are created' do
        let!(:question_sms_information) { create(:question_sms_information, question_group: question_group_initial) }
        let!(:question_sms_information2) { create(:question_sms_information, question_group: question_group_initial) }
        let!(:question_sms_information3) { create(:question_sms_information, question_group: question_group_initial) }

        context 'when today is desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'schedules sms sending job' do
            travel_to week_day.call(1).change({ hour: 7 }) do
              expect { subject }.to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob).at_least(2).times
            end
          end
        end

        context 'when today is NOT desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'does not schedule sms sending job' do
            travel_to week_day.call(2) do
              expect { subject }.not_to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end
      end

      context 'when multiple Sms questions are created' do
        let!(:question_sms) { create(:question_sms, question_group: question_group_initial) }
        let!(:question_sms2) { create(:question_sms, question_group: question_group_initial) }
        let!(:question_sms3) { create(:question_sms, question_group: question_group_initial) }

        context 'when today is desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'schedules sms sending job' do
            travel_to week_day.call(1).change({ hour: 7 }) do
              expect { subject }.to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob).at_least(2).times
            end
          end
        end

        context 'when today is NOT desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'does not schedule sms sending job' do
            travel_to week_day.call(2) do
              expect { subject }.not_to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end
      end

      context 'when multiple Sms and SmsInformation questions are created' do
        let!(:question_sms) { create(:question_sms, question_group: question_group_initial) }
        let!(:question_sms2) { create(:question_sms, question_group: question_group_initial) }
        let!(:question_sms3) { create(:question_sms, question_group: question_group_initial) }
        let!(:question_sms_information) { create(:question_sms_information, question_group: question_group_initial) }
        let!(:question_sms_information2) { create(:question_sms_information, question_group: question_group_initial) }
        let!(:question_sms_information3) { create(:question_sms_information, question_group: question_group_initial) }

        context 'when today is desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'schedules sms sending job' do
            travel_to week_day.call(1).change({ hour: 7 }) do
              expect { subject }.to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob).at_least(2).times
            end
          end
        end

        context 'when today is NOT desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'does not schedule sms sending job' do
            travel_to week_day.call(2) do
              expect { subject }.not_to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end
      end
    end

    context 'when the participant answered a Phone question with time ranges' do
      include ActiveSupport::Testing::TimeHelpers

      let!(:question_group_initial) do
        build(:question_group_initial,
              formulas: [],
              sms_schedule: {
                day_of_period: ['1'],
                questions_per_day: 1,
                time: {
                  exact: '8:00 AM'
                }
              })
      end
      let!(:question_sms_information) { create(:question_sms_information, question_group: question_group_initial) }
      let!(:classic_session) { create(:session, intervention: intervention) }
      let!(:classic_user_session) { create(:user_session, session: classic_session, user: user, user_intervention: user_intervention) }
      let!(:question_phone) { create(:question_phone, question_group: create(:question_group, session: classic_session)) }
      let!(:phone_answer) do
        create(:answer_phone, user_session: classic_user_session, question: question_phone,
                              body: {
                                'data' => [
                                  {
                                    'var' => 'phone',
                                    'value' => {
                                      'iso' => 'US',
                                      'number' => '202-555-0173',
                                      'prefix' => '+1',
                                      'confirmed' => true,
                                      'time_ranges' => [{ 'from' => '20', 'to' => '22' }]
                                    }
                                  }
                                ]
                              })
      end

      let(:scheduled_hour) do
        enqueued = ActiveJob::Base.queue_adapter.enqueued_jobs.select { |job| job[:job] == UserSessionJobs::SendQuestionSmsJob }
        Time.zone.at(enqueued.first[:at]).in_time_zone(ENV['CSV_TIMESTAMP_TIME_ZONE'] || user.time_zone).hour
      end

      context 'when the preferred time question is switched on' do
        it 'schedules inside the range chosen by the participant' do
          travel_to week_day.call(1).change({ hour: 7 }) do
            subject
            expect(scheduled_hour).to be_between(20, 22)
          end
        end
      end

      context 'when the preferred time question is switched off' do
        before { question_phone.update!(settings: question_phone.settings.merge('preferred_time' => false)) }

        it 'ignores the stored time ranges and keeps the question group schedule' do
          travel_to week_day.call(1).change({ hour: 7 }) do
            subject
            expect(scheduled_hour).to eq(8)
          end
        end
      end

      context 'when the question group overwrites the participant time settings' do
        let!(:question_group_initial) do
          build(:question_group_initial,
                formulas: [],
                sms_schedule: {
                  day_of_period: ['1'],
                  questions_per_day: 1,
                  overwrite_user_time_settings: true,
                  time: {
                    exact: '8:00 AM'
                  }
                })
        end

        it 'keeps the question group schedule even with the preferred time question switched on' do
          travel_to week_day.call(1).change({ hour: 7 }) do
            subject
            expect(scheduled_hour).to eq(8)
          end
        end
      end

      context 'when the question group has no time and the preferred time question is switched off' do
        let!(:default_time_range) { create(:time_range, from: 12, to: 17, default: true, label: :afternoon) }
        let!(:question_group_initial) do
          build(:question_group_initial,
                formulas: [],
                sms_schedule: {
                  day_of_period: ['1'],
                  questions_per_day: 1,
                  time: {}
                })
        end

        before { question_phone.update!(settings: question_phone.settings.merge('preferred_time' => false)) }

        it 'schedules inside the default time range' do
          travel_to week_day.call(1).change({ hour: 7 }) do
            subject
            expect(scheduled_hour).to be_between(12, 17)
          end
        end
      end
    end

    context 'when multiple question groups are created without any formulas, scheduled for the same day and one question per day' do
      let!(:question_group_initial) do
        build(:question_group_initial,
              formulas: [],
              sms_schedule: {
                day_of_period: ['1'],
                questions_per_day: 1,
                time: {
                  exact: '8:00 AM'
                }
              })
      end
      let!(:question_group) do
        create(:sms_question_group,
               session: session,
               formulas: [],
               sms_schedule: {
                 day_of_period: ['1'],
                 questions_per_day: 1,
                 time: {
                   exact: '8:00 AM'
                 }
               })
      end

      context 'when only one question per question group is created' do
        let!(:question_sms_information) { create(:question_sms_information, question_group: question_group_initial) }
        let!(:question_sms_information2) { create(:question_sms_information, question_group: question_group) }

        context 'when today is desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'schedules sms sending job' do
            travel_to week_day.call(1).change({ hour: 7 }) do
              expect { subject }.to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob).at_least(2).times
            end
          end
        end

        context 'when today is NOT desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'does not schedule sms sending job' do
            travel_to week_day.call(2) do
              expect { subject }.not_to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end
      end

      context 'when multiple SmsInformation questions per question group are created' do
        let!(:question_sms_information) { create(:question_sms_information, question_group: question_group_initial) }
        let!(:question_sms_information2) { create(:question_sms_information, question_group: question_group_initial) }
        let!(:question_sms_information3) { create(:question_sms_information, question_group: question_group_initial) }
        let!(:question_sms_information4) { create(:question_sms_information, question_group: question_group) }
        let!(:question_sms_information5) { create(:question_sms_information, question_group: question_group) }
        let!(:question_sms_information6) { create(:question_sms_information, question_group: question_group) }

        context 'when today is desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'schedules sms sending job' do
            travel_to week_day.call(1).change({ hour: 7 }) do
              expect { subject }.to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob).at_least(2).times
            end
          end
        end

        context 'when today is NOT desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'does not schedule sms sending job' do
            travel_to week_day.call(2) do
              expect { subject }.not_to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end
      end

      context 'when multiple Sms questions per question group are created' do
        let!(:question_sms) { create(:question_sms, question_group: question_group_initial) }
        let!(:question_sms2) { create(:question_sms, question_group: question_group_initial) }
        let!(:question_sms3) { create(:question_sms, question_group: question_group_initial) }
        let!(:question_sms4) { create(:question_sms, question_group: question_group) }
        let!(:question_sms5) { create(:question_sms, question_group: question_group) }
        let!(:question_sms6) { create(:question_sms, question_group: question_group) }

        context 'when today is desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'schedules sms sending job' do
            travel_to week_day.call(1).change({ hour: 7 }) do
              expect { subject }.to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob).at_least(2).times
            end
          end
        end

        context 'when today is NOT desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'does not schedule sms sending job' do
            travel_to week_day.call(2) do
              expect { subject }.not_to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end
      end

      context 'when multiple Sms and SmsInformation questions per question group are created' do
        let!(:question_sms) { create(:question_sms, question_group: question_group_initial) }
        let!(:question_sms2) { create(:question_sms, question_group: question_group_initial) }
        let!(:question_sms3) { create(:question_sms, question_group: question_group_initial) }
        let!(:question_sms_information) { create(:question_sms_information, question_group: question_group_initial) }
        let!(:question_sms_information2) { create(:question_sms_information, question_group: question_group_initial) }
        let!(:question_sms_information3) { create(:question_sms_information, question_group: question_group_initial) }
        let!(:question_sms4) { create(:question_sms, question_group: question_group) }
        let!(:question_sms5) { create(:question_sms, question_group: question_group) }
        let!(:question_sms6) { create(:question_sms, question_group: question_group) }
        let!(:question_sms_information4) { create(:question_sms_information, question_group: question_group) }
        let!(:question_sms_information5) { create(:question_sms_information, question_group: question_group) }
        let!(:question_sms_information6) { create(:question_sms_information, question_group: question_group) }

        context 'when today is desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'schedules sms sending job' do
            travel_to week_day.call(1).change({ hour: 7 }) do
              expect { subject }.to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob).at_least(2).times
            end
          end
        end

        context 'when today is NOT desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'does not schedule sms sending job' do
            travel_to week_day.call(2) do
              expect { subject }.not_to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end
      end
    end

    context 'when multiple question groups are created with conditional formulas, scheduled for the same day and one question per day' do
      let!(:question_group_initial) do
        build(:question_group_initial,
              formulas: [],
              sms_schedule: {
                day_of_period: ['1'],
                questions_per_day: 1,
                time: {
                  exact: '8:00 AM'
                }
              })
      end
      let!(:question_group) do
        create(:sms_question_group,
               session: session,
               formulas: [
                 {
                   'payload' => 'var',
                   'patterns' => [{ 'match' => '=3' }]
                 }
               ],
               sms_schedule: {
                 day_of_period: ['2'],
                 questions_per_day: 1,
                 time: {
                   exact: '8:00 AM'
                 }
               })
      end
      let!(:question_group2) do
        create(:sms_question_group,
               session: session,
               formulas: [
                 {
                   'payload' => 'var',
                   'patterns' => [{ 'match' => '=4' }]
                 }
               ],
               sms_schedule: {
                 day_of_period: ['2'],
                 questions_per_day: 1,
                 time: {
                   exact: '8:00 AM'
                 }
               })
      end
      let!(:control_question) { create(:question_sms, question_group: question_group_initial) }
      let!(:control_question_answer) do
        create(:answer_sms,
               question: control_question,
               user_session: user_session,
               body: {
                 data: [{ value: '3', var: 'var' }]
               })
      end

      context 'when only one question per question group is created' do
        let!(:question_sms_information) { create(:question_sms_information, question_group: question_group) }
        let!(:question_sms_information2) { create(:question_sms_information, question_group: question_group2) }

        context 'when today is desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'schedules sms sending job' do
            travel_to week_day.call(2).change({ hour: 7 }) do
              expect { subject }.to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
                                      .with(user.id, question_sms_information.id, user_session.id, false)
            end
          end
        end

        context 'when today is NOT desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'does not schedule sms sending job' do
            travel_to week_day.call(3) do
              expect { subject }.not_to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end
      end

      context 'when multiple SmsInformation questions per question group are created' do
        let!(:question_sms_information) { create(:question_sms_information, question_group: question_group) }
        let!(:question_sms_information2) { create(:question_sms_information, question_group: question_group) }
        let!(:question_sms_information3) { create(:question_sms_information, question_group: question_group) }
        let!(:question_sms_information4) { create(:question_sms_information, question_group: question_group2) }
        let!(:question_sms_information5) { create(:question_sms_information, question_group: question_group2) }
        let!(:question_sms_information6) { create(:question_sms_information, question_group: question_group2) }

        context 'when today is desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'schedules sms sending job' do
            travel_to week_day.call(2).change({ hour: 7 }) do
              expect { subject }.to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
                                      .with(user.id, question_sms_information.id, user_session.id, false)
            end
          end
        end

        context 'when today is NOT desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'does not schedule sms sending job' do
            travel_to week_day.call(3) do
              expect { subject }.not_to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end
      end

      context 'when multiple Sms questions per question group are created' do
        let!(:question_sms) { create(:question_sms, question_group: question_group) }
        let!(:question_sms2) { create(:question_sms, question_group: question_group) }
        let!(:question_sms3) { create(:question_sms, question_group: question_group) }
        let!(:question_sms4) { create(:question_sms, question_group: question_group2) }
        let!(:question_sms5) { create(:question_sms, question_group: question_group2) }
        let!(:question_sms6) { create(:question_sms, question_group: question_group2) }

        context 'when today is desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'schedules sms sending job' do
            travel_to week_day.call(2).change({ hour: 7 }) do
              expect { subject }.to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
                                      .with(user.id, question_sms.id, user_session.id, false)
            end
          end
        end

        context 'when today is NOT desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'does not schedule sms sending job' do
            travel_to week_day.call(3) do
              expect { subject }.not_to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end
      end

      context 'when multiple Sms and SmsInformation questions per question group are created' do
        let!(:question_sms_information) { create(:question_sms_information, question_group: question_group) }
        let!(:question_sms_information2) { create(:question_sms_information, question_group: question_group) }
        let!(:question_sms_information3) { create(:question_sms_information, question_group: question_group) }
        let!(:question_sms_information4) { create(:question_sms_information, question_group: question_group2) }
        let!(:question_sms_information5) { create(:question_sms_information, question_group: question_group2) }
        let!(:question_sms_information6) { create(:question_sms_information, question_group: question_group2) }
        let!(:question_sms) { create(:question_sms, question_group: question_group) }
        let!(:question_sms2) { create(:question_sms, question_group: question_group) }
        let!(:question_sms3) { create(:question_sms, question_group: question_group) }
        let!(:question_sms4) { create(:question_sms, question_group: question_group2) }
        let!(:question_sms5) { create(:question_sms, question_group: question_group2) }
        let!(:question_sms6) { create(:question_sms, question_group: question_group2) }

        context 'when today is desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'schedules sms sending job' do
            travel_to week_day.call(2).change({ hour: 7 }) do
              expect { subject }.to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
                                      .with(user.id, question_group.questions.order(:position).first.id, user_session.id, false)
            end
          end
        end

        context 'when today is NOT desired day' do
          include ActiveSupport::Testing::TimeHelpers

          it 'does not schedule sms sending job' do
            travel_to week_day.call(3) do
              expect { subject }.not_to have_enqueued_job(UserSessionJobs::SendQuestionSmsJob)
            end
          end
        end
      end
    end
  end
end
