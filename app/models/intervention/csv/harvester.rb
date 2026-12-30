# frozen_string_literal: true

class Intervention::Csv::Harvester
  include Intervention::Csv::Tlfb
  include DateTimeInterface

  DEFAULT_VALUE = 888
  VIDEO_STATS_KEYS = %i[video_url video_start video_end progress played_seconds].freeze
  attr_reader :sessions, :period
  attr_accessor :header, :rows, :users, :user_column

  def initialize(sessions, period)
    @sessions = sessions
    @period = period
    @header = []
    @rows = []
    @users = {}
    @user_column = []
  end

  def collect
    set_headers
    preload_participant_uploads
    set_rows
    self
  end

  private

  def set_headers
    sessions.order(:position).each do |session|
      number_of_attempts(session).times do |index|
        session.fetch_variables.each do |question_hash|
          question_hash[:variables].each do |var|
            header << add_session_variable_to_question_variable(session, var, index, multiple_fill_indicator_for(session))
            next unless question_hash[:video_enabled]

            VIDEO_STATS_KEYS.each do |key|
              header << "#{add_session_variable_to_question_variable(session, var, index,
                                                                     multiple_fill_indicator_for(session))}.video_stats.#{key}"
            end
          end
        end

        header.concat(information_only_screen_videos_header(session, index, multiple_fill_indicator_for(session)))
        header.concat(sms_links_header(session, index, multiple_fill_indicator_for(session)))
        header.concat(session_metadata(session, index, multiple_fill_indicator_for(session)))
        header.concat(ra_fulfillment_headers(session, index, multiple_fill_indicator_for(session)))
        header.concat(quick_exit_header(session, index, multiple_fill_indicator_for(session)))
        header.concat(health_clinic_headers(session, index, multiple_fill_indicator_for(session)))
      end
    end

    header.unshift(hf_headers(sessions))
    header.unshift(sms_phone_headers(sessions))
    header.unshift(sms_campaign_headers)
    header.unshift(predefined_user_headers(sessions))
    header.flatten!
    header.unshift(:email)
    header.unshift(:user_id)
  end

  def session_metadata(session, index, multiple_fill)
    [column_name(multiple_fill, session, 'metadata.session_start', index + 1), column_name(multiple_fill, session, 'metadata.session_end', index + 1),
     column_name(multiple_fill, session, 'metadata.session_duration', index + 1),
     column_name(multiple_fill, session, 'metadata.finish_reason', index + 1)]
  end

  def ra_fulfillment_headers(session, index, multiple_fill)
    return [] unless session.type == 'Session::ResearchAssistant'

    [
      column_name(multiple_fill, session, 'metadata.fulfilled_by_email', index + 1),
      column_name(multiple_fill, session, 'metadata.fulfilled_at', index + 1)
    ]
  end

  def quick_exit_header(session, index, multiple_fill)
    return [] unless session.intervention.quick_exit

    [column_name(multiple_fill, session, 'metadata.quick_exit', index + 1)]
  end

  def health_clinic_headers(session, index, multiple_fill)
    return [] unless export_health_clinic?

    [column_name(multiple_fill, session, 'metadata.health_clinic_name', index + 1),
     column_name(multiple_fill, session, 'metadata.health_system_name', index + 1)]
  end

  def export_health_clinic?
    organization_for_export.present?
  end

  def organization_for_export
    return @organization_for_export if defined?(@organization_for_export)

    @organization_for_export = sessions.first&.intervention&.organization
  end

  def health_clinic_names
    return @health_clinic_names if defined?(@health_clinic_names)

    @health_clinic_names = if organization_for_export.nil?
                             {}
                           else
                             organization_for_export.health_clinics.where(id: health_clinic_ids)
                                                    .pluck(:id, :name, 'health_systems.name')
                                                    .to_h { |id, clinic_name, system_name| [id, [clinic_name, system_name]] }
                           end
  end

  def health_clinic_ids
    @health_clinic_ids ||= user_sessions.filter_map(&:health_clinic_id).uniq
  end

  def sms_links_header(session, index, multiple_fill)
    column_names = []
    sms_plan_links(session).each_with_index do |(_sms_plan, sms_links), sms_plan_index|
      sms_links.each do |sms_link|
        prefix = sms_link_column_prefix(sms_plan_index, sms_link)
        column_names << [column_name(multiple_fill, session, "#{prefix}.timestamps", index + 1),
                         column_name(multiple_fill, session, "#{prefix}.totalclicks", index + 1)]
      end
    end

    column_names
  end

  def sms_plan_links(session)
    @sms_plan_links ||= {}
    @sms_plan_links[session.id] ||= session.sms_plans.map { |sms_plan| [sms_plan, sms_plan.sms_links.sort_by(&:id)] }
  end

  def sms_link_column_prefix(sms_plan_index, sms_link)
    plan_index = sms_plan_index.to_i + 1
    if sms_link.variant_id.present?
      variant_pos = (sms_link.variant&.position || 0) + 1
      "sms_messaging_#{plan_index}.variant_#{variant_pos}.link_#{sms_link.variable}"
    else
      "sms_messaging_#{plan_index}.link_#{sms_link.variable}"
    end
  end

  def information_only_screen_videos_header(session, index, multiple_fill)
    column_names = []

    information_video_questions(session).each_with_index do |_question, question_index|
      VIDEO_STATS_KEYS.each do |key|
        column_names << [column_name(multiple_fill, session, "video_stats.question_information_only_#{question_index + 1}.#{key}", index + 1)]
      end
    end

    column_names
  end

  def ignored_types
    %w[Question::Feedback Question::Information Question::Finish Question::ThirdParty Question::SmsInformation]
  end

  def add_session_variable_to_question_variable(session, variable, index, multiple_fill)
    variable = 'metadata.phonetic_name' if variable.eql?('.:name:.')

    column_name(multiple_fill, session, variable, index + 1)
  end

  def preload_participant_uploads
    Answer::FileUpload.preload_participant_uploads(
      grouped_and_sorted_user_sessions.flat_map { |grouped| grouped.second.flat_map { |user_session| user_session.answers.to_a } }
    )
  end

  def set_rows
    grouped_and_sorted_user_sessions.each_with_index do |grouped_user_sessions, row_index|
      initialize_row
      set_user_data(row_index, grouped_user_sessions.second.first)
      predefined_user_data(row_index, grouped_user_sessions.second.first.user)
      sms_campaign_data(row_index, grouped_user_sessions.first)
      sms_phone_data(row_index, grouped_user_sessions.second)

      grouped_user_sessions.second.each do |user_session|
        number_of_attempts = calculate_number_of_attempts_for(user_session)
        multiple_fill_indicator_for_session = multiple_fill_indicator_for(user_session.session)
        user_session_answers = user_session.answers
        user_session_answers.each do |answer|
          answer_attempt = calculate_answer_attempt(answer, user_session_answers)
          set_default_value(user_session, answer, row_index, answer_attempt, multiple_fill_indicator_for_session)
          next if answer.skipped

          answer.body_data&.each do |data|
            var_index = header.index(column_name(multiple_fill_indicator_for_session, user_session.session, answer.csv_header_name(data),
                                                 answer_attempt))

            next if var_index.blank?

            var_value = answer.csv_row_value(data)
            rows[row_index][var_index] = var_value

            VIDEO_STATS_KEYS.each do |key|
              var_video_index = header.index("#{column_name(multiple_fill_indicator_for_session,
                                                            user_session.session,
                                                            answer.csv_header_name(data),
                                                            answer_attempt)}.video_stats.#{key}")

              rows[row_index][var_video_index] = answer.csv_row_video_stats[key] if var_video_index
            end
          end
        end
        fill_by_tlfb_research(row_index, user_session, number_of_attempts, multiple_fill_indicator_for_session)
        information_only_screen_videos(user_session.session, user_session, row_index, number_of_attempts, multiple_fill_indicator_for_session)
        sms_links(user_session.session, user_session, row_index, number_of_attempts, multiple_fill_indicator_for_session)
        metadata(user_session.session, user_session, row_index, number_of_attempts, multiple_fill_indicator_for_session)
        ra_fulfillment_data(user_session, row_index, number_of_attempts, multiple_fill_indicator_for_session)
        quick_exit(user_session.session, row_index, user_session, number_of_attempts, multiple_fill_indicator_for_session)
        health_clinic_data(user_session.session, user_session, row_index, number_of_attempts, multiple_fill_indicator_for_session)
      end

      fill_hf_initial_screen(row_index, grouped_user_sessions.second.first)
    end
  end

  def multiple_fill_indicator_for(session)
    if session.type == 'Session::Sms'
      number_of_attempts(session) > 1
    else
      session.multiple_fill
    end
  end

  def calculate_number_of_attempts_for(user_session)
    session = user_session.session

    if session.type == 'Session::Sms'
      number_of_attempts(session)
    else
      user_session.number_of_attempts
    end
  end

  def calculate_answer_attempt(answer, user_session_answers)
    if answer.user_session.session.type == 'Session::Sms'
      ordered_ids = user_session_answers.where(question_id: answer.question_id).order(:created_at).pluck(:id)
      ordered_ids.index(answer.id) + 1
    else
      answer.user_session.number_of_attempts
    end
  end

  def number_of_attempts(session)
    if session.type == 'Session::Sms'
      user_session_ids = user_sessions.where(session_id: session.id).select(:id)

      Answer
        .where(user_session_id: user_session_ids)
        .group(:user_session_id, :question_id)
        .unscope(:order)
        .pluck('count(question_id)')
        .max || 1
    else
      user_sessions.where(session_id: session.id).maximum(:number_of_attempts) || 1
    end
  end

  def metadata(session, user_session, row_index, approach_number, multiple_fill)
    session_headers_index = header.index(column_name(multiple_fill, session, 'metadata.session_start', approach_number))
    session_start = user_session.answers.first&.created_at || user_session.created_at
    session_end = user_session.finished_at
    unless session_end.nil?
      rows[row_index][session_headers_index + 2] = time_diff(session_start, session_end) # session duration
      rows[row_index][session_headers_index + 1] = session_end
    end
    rows[row_index][session_headers_index] = session_start
    rows[row_index][session_headers_index + 3] = user_session.finish_reason
  end

  def ra_fulfillment_data(user_session, row_index, approach_number, multiple_fill)
    return unless user_session.is_a?(UserSession::ResearchAssistant)

    session = user_session.session
    email_index = header.index(column_name(multiple_fill, session, 'metadata.fulfilled_by_email', approach_number))
    rows[row_index][email_index] = user_session.fulfilled_by&.email if email_index

    at_index = header.index(column_name(multiple_fill, session, 'metadata.fulfilled_at', approach_number))
    rows[row_index][at_index] = user_session.finished_at if at_index
  end

  def quick_exit(session, row_index, user_session, approach_number, multiple_fill)
    session_header_index = header.index(column_name(multiple_fill, session, 'metadata.quick_exit', approach_number))

    rows[row_index][session_header_index] = boolean_to_int(user_session.quick_exit) if session_header_index.present?
  end

  def health_clinic_data(session, user_session, row_index, approach_number, multiple_fill)
    clinic_index = header.index(column_name(multiple_fill, session, 'metadata.health_clinic_name', approach_number))
    system_index = header.index(column_name(multiple_fill, session, 'metadata.health_system_name', approach_number))
    return if clinic_index.nil? || system_index.nil?

    clinic_name, system_name = health_clinic_names[user_session.health_clinic_id]
    rows[row_index][clinic_index] = clinic_name
    rows[row_index][system_index] = system_name
  end

  def sms_links(session, user_session, row_index, approach_number, multiple_fill)
    sms_plan_links(session).each_with_index do |(_sms_plan, links), sms_plan_index|
      links.each do |sms_link|
        prefix = sms_link_column_prefix(sms_plan_index, sms_link)
        session_header_index = header.index(
          column_name(multiple_fill, session, "#{prefix}.timestamps", approach_number)
        )
        total_clicks_index = header.index(
          column_name(multiple_fill, session, "#{prefix}.totalclicks", approach_number)
        )

        write_click_cells(row_index, session_header_index, total_clicks_index, sms_link, user_session.user_id)
      end
    end
  end

  def write_click_cells(row_index, timestamps_index, total_clicks_index, sms_link, user_id)
    timestamps = entered_timestamps_for(sms_link, user_id)
    rows[row_index][timestamps_index] = timestamps.join(' | ')
    rows[row_index][total_clicks_index] = timestamps.count
  end

  def entered_timestamps_for(sms_link, user_id)
    clicks_by_link_and_user[[sms_link.id, user_id]] || []
  end

  def clicks_by_link_and_user
    @clicks_by_link_and_user ||= load_clicks_by_link_and_user
  end

  def load_clicks_by_link_and_user
    link_ids = tracked_sms_link_ids
    return {} if link_ids.empty?

    SmsLinksUser.where(sms_link_id: link_ids)
                .pluck(:sms_link_id, :user_id, :entered_timestamps)
                .to_h { |sms_link_id, user_id, timestamps| [[sms_link_id, user_id], timestamps] }
  end

  def tracked_sms_link_ids
    (plan_sms_link_ids + campaign_sms_links.map { |_prefix, sms_link| sms_link.id }).uniq
  end

  def plan_sms_link_ids
    sessions.flat_map { |session| sms_plan_links(session).flat_map { |_sms_plan, links| links.map(&:id) } }
  end

  def information_video_questions(session)
    @information_video_questions ||= {}
    @information_video_questions[session.id] ||=
      session.questions.where(type: 'Question::Information').where("(settings -> 'video')::boolean is TRUE").to_a
  end

  def information_only_screen_videos(session, user_session, row_index, approach_number, multiple_fill)
    information_video_questions(session).each_with_index do |question, index|
      answer = question.answers.where(user_session: user_session).first

      VIDEO_STATS_KEYS.each do |key|
        video_stats_header_index = header.index(
          column_name(multiple_fill, session, "video_stats.question_information_only_#{index + 1}.#{key}", approach_number)
        )

        rows[row_index][video_stats_header_index] = answer&.csv_row_video_stats&.dig(key) || 'Not finished'
      end
    end
  end

  def users
    user_ids = UserSession.where(session_id: session_ids).pluck(:user_id)
    User.where(id: user_ids).includes(:user_sessions)
  end

  def session_ids
    @session_ids ||= sessions.pluck(:id)
  end

  def user_sessions
    @user_sessions ||= if period.present?
                         UserSession.where(session_id: session_ids).where(created_at: period).includes(:user, :session, :answers)
                       else
                         UserSession.where(session_id: session_ids).includes(:user, :session, :answers)
                       end
  end

  def initialize_row
    rows << Array.new(header.size)
  end

  def set_user_data(index, user_session)
    rows[index][0] = user_session.user_id
    rows[index][1] = user_session.user.email
  end

  def set_default_value(user_session, answer, row_index, number_of_attempt, multiple_fill)
    return unless answer.skipped

    answer.question.csv_header_names.each do |variable|
      var_index = header.index(column_name(multiple_fill, user_session.session, variable, number_of_attempt))

      next if var_index.blank?

      rows[row_index][var_index] = DEFAULT_VALUE
    end
  end

  def hf_headers(sessions)
    return [] unless sessions.first&.intervention&.hfhs_access

    hf_initial_question = Question::HenryFordInitial.joins(:question_group).find_by(question_group: { session: sessions })
    return [] if hf_initial_question.nil?

    hf_initial_question.csv_header_names
  end

  def predefined_user_headers(sessions)
    return [] if sessions.first&.intervention&.predefined_user_parameters.blank?

    %i[first_name last_name external_id full_number].map { |column| "predefined_participant.#{column}" }
  end

  def predefined_user_data(row_index, user)
    %i[first_name last_name external_id full_number].each do |column|
      var_index = header.index("predefined_participant.#{column}")
      next if var_index.nil?

      rows[row_index][var_index] = user.send(column)
    end
  end

  def campaign_sms_links
    @campaign_sms_links ||= collect_campaign_sms_links
  end

  def collect_campaign_sms_links
    intervention = sessions.first&.intervention
    return [] if intervention.nil?

    intervention.sms_campaigns.order(:created_at, :id).flat_map.with_index(1) do |campaign, index|
      campaign.sms_links.order(:created_at, :id).map { |sms_link| ["sms_campaign_#{index}.link_#{sms_link.variable}", sms_link] }
    end
  end

  def sms_campaign_headers
    campaign_sms_links.flat_map { |prefix, _sms_link| ["#{prefix}.timestamps", "#{prefix}.totalclicks"] }
  end

  def sms_campaign_data(row_index, user_id)
    campaign_sms_links.each do |prefix, sms_link|
      timestamps_index = header.index("#{prefix}.timestamps")
      total_clicks_index = header.index("#{prefix}.totalclicks")
      next if timestamps_index.nil? || total_clicks_index.nil?

      write_click_cells(row_index, timestamps_index, total_clicks_index, sms_link, user_id)
    end
  end

  def sms_phone_headers(sessions)
    return [] unless sessions.any? { |session| session.type == 'Session::Sms' }

    ['sms_participant.phone_number']
  end

  def sms_phone_data(row_index, grouped_user_sessions)
    var_index = header.index('sms_participant.phone_number')
    return if var_index.nil?

    # Find the first SMS user session with phone data
    sms_user_session = grouped_user_sessions.find do |user_session|
      user_session.is_a?(UserSession::Sms) && user_session.sms_full_number.present?
    end

    rows[row_index][var_index] = sms_user_session&.sms_full_number
  end

  def fill_hf_initial_screen(row_index, user_session)
    return unless user_session.session.intervention.hfhs_access

    question = ::Question::HenryFordInitial.joins(:answers).find_by(answers: { user_session: user_session })
    attrs = question&.csv_decoded_attrs
    patient_details = patient_details(user_session, attrs)
    return if patient_details.blank?

    attrs = question.rename_attrs(attrs)
    attrs.each_with_index do |column, index|
      var_index = header.index("henry_ford_health.#{column}")
      next if var_index.nil?

      rows[row_index][var_index] = patient_details[index]
    end
  end

  def patient_details(user_session, attrs)
    details = user_session.user.hfhs_patient_detail&.attributes
    details&.fetch_values(*attrs)
  end

  def column_name(multiple_fill, session, suffix, approach_number = nil)
    if multiple_fill
      "#{session.variable}.approach_number_#{approach_number || 1}.#{suffix}"
    else
      "#{session.variable}.#{suffix}"
    end
  end

  def grouped_and_sorted_user_sessions
    @grouped_and_sorted_user_sessions ||= user_sessions.group_by(&:user_id).sort_by do |grouped_user_sessions_per_user|
      grouped_user_sessions_per_user[1].min_by(&:created_at).created_at
    end
  end
end
