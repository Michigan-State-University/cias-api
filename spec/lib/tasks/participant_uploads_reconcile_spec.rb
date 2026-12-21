# frozen_string_literal: true

RSpec.describe 'participant_uploads_reconcile' do
  include ActiveJob::TestHelper

  let(:task_name) { 'participant_uploads_reconcile' }

  before do
    Rails.application.load_tasks if Rake::Task.tasks.empty?
  end

  def invoke
    task = Rake::Task[task_name]
    task.reenable
    task.invoke
  end

  it 'enqueues the reconcile job' do
    expect { invoke }.to have_enqueued_job(ParticipantUploads::ReconcileJob).exactly(:once)
  end

  it 'hands a stalled upload back to the scanner once the job runs' do
    upload = create(:participant_upload)
    stalled_at = (ParticipantUploads::ReconcileJob::STALE_AFTER + 1.minute).ago
    upload.update_columns(created_at: stalled_at, updated_at: stalled_at)

    invoke

    expect { perform_enqueued_jobs(only: ParticipantUploads::ReconcileJob) }
      .to have_enqueued_job(ParticipantUploads::ScanJob).with(upload.id)
  end
end
