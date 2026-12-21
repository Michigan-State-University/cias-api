# frozen_string_literal: true

class V1::UserSessions::QuestionsController < V1Controller
  before_action :validate_intervention_status

  def index
    authorize! :read, user_session

    next_question = flow_service.user_session_question(preview_question_id)
    response = V1::Question::Response.call(next_question, current_v1_user)

    render json: response
  end

  def previous
    authorize! :read, user_session

    response = V1::UserSessions::PreviousQuestionService.call(user_session, current_question_id)

    render json: response_with_additional_details(response)
  end

  private

  def intervention
    @intervention ||= user_session.session.intervention
  end

  def flow_service
    V1::FlowService.new(user_session)
  end

  def user_session
    UserSession.find(params[:user_session_id])
  end

  def preview_question_id
    params[:preview_question_id]
  end

  def current_question_id
    params[:current_question_id]
  end

  def response_with_additional_details(data)
    response = serialized_hash(data[:question]).merge({ answer: serialized_hash(data[:answer], Answer)[:data] })
    if current_v1_user.hfhs_patient_detail_id?
      patient_detail = serialized_hash(current_v1_user.hfhs_patient_detail, HfhsPatientDetail)[:data][:attributes]
      # TODO: stop sending hfhs_patient_detail, the old name, once its one-release window ends.
      response = response.merge(ehr_patient_detail: patient_detail, hfhs_patient_detail: patient_detail)
    end
    response
  end
end
