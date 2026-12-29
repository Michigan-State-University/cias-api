# frozen_string_literal: true

class V1::Ehr::PatientDetailsController < V1Controller
  # `with:` keeps a plain 429; the Rails 8.1 default raises TooManyRequests.
  rate_limit to: 10, within: 10.minutes, by: -> { current_v1_user.id },
             with: -> { head :too_many_requests }, only: %i[verify verify_by_code]

  def verify
    authorize! :read, UserSession
    authorize_ehr_verify_session!

    result = V1::Ehr::VerifyService.call(current_v1_user, patient_detail_params, session_id)
    render json: serialized_hash(result, HfhsPatientDetail)
  end

  def verify_by_code
    authorize! :read, UserSession
    authorize_ehr_scan_session!

    result = V1::Ehr::HandleBarCodeService.call(current_v1_user, verify_code_params)

    render json: serialized_hash(result, 'HfhsPatientDetailAnonymized')
  end

  private

  def patient_detail_params
    params.expect(patient_data_key => %i[id first_name last_name dob sex zip_code phone_number phone_type mrn])
  end

  def verify_code_params
    params.expect(patient_data_key => %i[barcode])
  end

  # hfhs_patient_data is the old name, accepted for one release; the new key wins when both are sent.
  def patient_data_key
    params.key?(:hfhs_patient_data) && !params.key?(:ehr_patient_data) ? :hfhs_patient_data : :ehr_patient_data
  end

  def session_id
    params[:session_id]
  end

  def authorize_ehr_verify_session!
    return if answering_ehr_session?

    raise CanCan::AccessDenied, I18n.t('ehr.error.session.verify_not_allowed')
  end

  def authorize_ehr_scan_session!
    return if Ehr::Settings.barcode_scan_available? && answering_ehr_session?

    raise CanCan::AccessDenied, I18n.t('ehr.error.session.not_allowed')
  end

  # cias-web keeps sending the previous session's id after the API moves the participant on.
  def answering_ehr_session?
    intervention = Session.find_by(id: params.expect(:session_id))&.intervention
    return false unless intervention&.hfhs_access?

    ehr_session_ids = intervention.sessions.joins(:questions).where(questions: { type: 'Question::HenryFordInitial' }).select(:id)
    current_v1_user.user_sessions.exists?(session_id: ehr_session_ids, finished_at: nil)
  end
end
