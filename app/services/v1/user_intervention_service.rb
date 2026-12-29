# frozen_string_literal: true

class V1::UserInterventionService
  attr_reader :user_intervention, :current_user_session_id

  def initialize(user_intervention_id, current_user_session_id)
    @user_intervention = UserIntervention.find(user_intervention_id)
    @current_user_session_id = current_user_session_id
  end

  def var_values(always_include_session_var = false)
    user_sessions.each_with_object({}) do |user_session, var_values|
      include_session_var = always_include_session_var ? true : current_user_session_id != user_session.id
      var_values.merge!(user_session.all_var_values(include_session_var: include_session_var))
    end
  end

  def unchecked_option_variables
    sessions = user_sessions.includes(:session).to_a
    multiple_answers_by_user_session = Answer::Multiple.confirmed.where(user_session_id: sessions.map(&:id))
                                                       .where(skipped: [false, nil])
                                                       .includes(:question).group_by(&:user_session_id)

    sessions.flat_map do |user_session|
      include_session_var = current_user_session_id != user_session.id

      multiple_answers_by_user_session.fetch(user_session.id, []).flat_map do |answer|
        unchecked = answer.question&.question_variables.to_a.compact_blank - answer.body_data.pluck('var')
        unchecked.map { |name| user_session.var_key(name, include_session_var) }
      end
    end
  end

  private

  def user_sessions
    user_intervention.latest_user_sessions
  end
end
