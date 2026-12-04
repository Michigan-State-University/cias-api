# frozen_string_literal: true

desc 'This tasks are called by the Heroku scheduler add-on'
task interventions_schedule: :environment do
  start_end_at = Date.current.all_day
  interventions = Intervention.joins(:user_interventions).where(schedule_at: start_end_at)
                              .or(Intervention.joins(:user_interventions).where(user_interventions: { schedule_at: start_end_at }))

  users = User.where(id: interventions.users)
  interventions.each do |intervention|
    intervention.user_interventions.each do |user_intervention|
      InvitationMailer.with(locale: intervention.language_code)
                      .added_user_to_intervention(users.find(user_intervention.user_id).email, intervention).deliver_now
    end
  end
end

desc 'Purge SMS inbound receipts older than the retention window (called by the Heroku scheduler add-on)'
task purge_sms_inbound_receipts: :environment do
  SmsInboundReceipt.purge_stale
end

desc 'Expire Aztec-code drafts nobody confirmed'
task hfhs_clear_abandoned_patient_details: :environment do
  Hfhs::ClearAbandonedPatientDetailsJob.perform_later
end

desc 'Reconcile participant uploads the scanner left behind (called by the Heroku scheduler add-on)'
task participant_uploads_reconcile: :environment do
  ParticipantUploads::ReconcileJob.perform_later
end
