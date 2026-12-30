# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Intervention::Csv::Harvester do
  subject { described_class.new(intervention.sessions, nil).collect }

  let(:participant) { create(:user, :confirmed, :participant) }
  let(:organization) { create(:organization) }
  let(:health_system) { create(:health_system, name: 'System A', organization: organization) }
  let(:health_clinic) { create(:health_clinic, name: 'Clinic A', health_system: health_system) }
  let(:other_health_clinic) { create(:health_clinic, name: 'Clinic B', health_system: health_system) }
  let!(:intervention) { create(:intervention, organization: organization) }
  let!(:session) { create(:session, intervention: intervention, variable: 'sess1') }
  let!(:question_group) { create(:question_group, session: session) }
  let!(:question) { create(:question_single, question_group: question_group) }

  def user_session_in(clinic, user: participant, session_record: session)
    user_intervention = create(:user_intervention, user: user, intervention: intervention, health_clinic_id: clinic.id)
    create(:user_session, user: user, session: session_record, user_intervention: user_intervention, health_clinic: clinic)
  end

  def cell(variable, user: participant)
    index = subject.header.index(variable)
    row = subject.rows.find { |candidate| candidate.first == user.id }
    [index, index && row && row[index]]
  end

  context 'when the intervention belongs to an organization' do
    before { user_session_in(health_clinic) }

    it 'adds the health clinic columns per session' do
      expect(subject.header).to include('sess1.metadata.health_clinic_name', 'sess1.metadata.health_system_name')
    end

    it 'never adds the internal clinic id' do
      expect(subject.header).not_to include('sess1.metadata.health_clinic_id')
    end

    it 'writes the clinic and health system name' do
      expect(cell('sess1.metadata.health_clinic_name').last).to eq('Clinic A')
      expect(cell('sess1.metadata.health_system_name').last).to eq('System A')
    end

    it 'places the columns after finish_reason' do
      finish_index = subject.header.index('sess1.metadata.finish_reason')
      clinic_index = subject.header.index('sess1.metadata.health_clinic_name')

      expect(clinic_index).to be > finish_index
      expect(subject.header[clinic_index + 1]).to eq('sess1.metadata.health_system_name')
    end
  end

  context 'when two participants fill the session in two clinics' do
    let(:second_participant) { create(:user, :confirmed, :participant) }

    before do
      user_session_in(health_clinic)
      user_session_in(other_health_clinic, user: second_participant)
    end

    it 'gives every row its own clinic' do
      expect(cell('sess1.metadata.health_clinic_name').last).to eq('Clinic A')
      expect(cell('sess1.metadata.health_clinic_name', user: second_participant).last).to eq('Clinic B')
    end
  end

  context 'when two health systems of one organization hold a clinic of the same name' do
    let(:second_participant) { create(:user, :confirmed, :participant) }
    let(:other_health_system) { create(:health_system, name: 'System B', organization: organization) }
    let(:twin_health_clinic) { create(:health_clinic, name: 'Clinic A', health_system: other_health_system) }

    before do
      user_session_in(health_clinic)
      user_session_in(twin_health_clinic, user: second_participant)
    end

    it 'tells the two clinics apart by the health system name' do
      expect(cell('sess1.metadata.health_clinic_name').last).to eq('Clinic A')
      expect(cell('sess1.metadata.health_system_name').last).to eq('System A')
      expect(cell('sess1.metadata.health_clinic_name', user: second_participant).last).to eq('Clinic A')
      expect(cell('sess1.metadata.health_system_name', user: second_participant).last).to eq('System B')
    end
  end

  context 'when the participant fills two sessions' do
    let!(:second_session) { create(:session, intervention: intervention, variable: 'sess2') }
    let!(:second_question_group) { create(:question_group, session: second_session) }
    let!(:second_question) { create(:question_single, question_group: second_question_group) }

    before do
      user_intervention = create(:user_intervention, user: participant, intervention: intervention, health_clinic_id: health_clinic.id)
      create(:user_session, user: participant, session: session, user_intervention: user_intervention, health_clinic: health_clinic)
      create(:user_session, user: participant, session: second_session, user_intervention: user_intervention, health_clinic: health_clinic)
    end

    it 'gives every session its own clinic columns in one row' do
      expect(subject.rows.size).to eq(1)
      expect(cell('sess1.metadata.health_clinic_name').last).to eq('Clinic A')
      expect(cell('sess2.metadata.health_clinic_name').last).to eq('Clinic A')
    end
  end

  context 'when the intervention has no organization' do
    let!(:intervention) { create(:intervention) }

    before { create(:user_session, user: participant, session: session) }

    it 'adds no health clinic columns' do
      expect(subject.header).not_to include('sess1.metadata.health_clinic_name', 'sess1.metadata.health_system_name')
    end
  end

  context 'when henry ford access is on' do
    let!(:intervention) { create(:intervention, hfhs_access: true, organization: organization) }
    let(:participant) { create(:user, :confirmed, :participant, :with_hfhs_patient_detail) }
    let!(:hf_question) { create(:question_henry_ford_initial_screen, question_group: question_group) }

    before do
      user_session = user_session_in(health_clinic)
      create(:answer_henry_ford_initial, question: hf_question, user_session: user_session)
    end

    it 'exports the clinic next to the henry ford columns' do
      expect(subject.header).to include('henry_ford_health.patient_id', 'sess1.metadata.health_clinic_name')
      expect(cell('sess1.metadata.health_clinic_name').last).to eq('Clinic A')
    end
  end

  context 'when the clinic belongs to another organization' do
    let(:other_organization) { create(:organization) }
    let(:other_health_system) { create(:health_system, organization: other_organization) }
    let(:foreign_health_clinic) { create(:health_clinic, name: 'Foreign Clinic', health_system: other_health_system) }

    before { user_session_in(foreign_health_clinic) }

    it 'never writes the name of a clinic outside the organization' do
      expect(cell('sess1.metadata.health_clinic_name').last).to be_nil
      expect(cell('sess1.metadata.health_system_name').last).to be_nil
    end
  end

  context 'when the clinic is soft-deleted' do
    before do
      user_session_in(health_clinic)
      health_clinic.update_columns(deleted_at: Time.current)
    end

    it 'still writes the name of the deleted clinic' do
      expect(cell('sess1.metadata.health_clinic_name').last).to eq('Clinic A')
      expect(cell('sess1.metadata.health_system_name').last).to eq('System A')
    end
  end

  context 'when a period filter is given' do
    subject { described_class.new(intervention.sessions, period).collect }

    let(:period) { 1.day.from_now..2.days.from_now }

    before { user_session_in(health_clinic) }

    it 'keeps the columns even when the period matches no user session' do
      expect(subject.header).to include('sess1.metadata.health_clinic_name', 'sess1.metadata.health_system_name')
    end
  end

  context 'when the session is filled more than once' do
    let!(:session) { create(:session, :multiple_times, intervention: intervention, variable: 'sess1') }

    before do
      user_intervention = create(:user_intervention, user: participant, intervention: intervention, health_clinic_id: health_clinic.id)
      create(:user_session, user: participant, session: session, user_intervention: user_intervention,
                            health_clinic: health_clinic, multiple_fill: true, number_of_attempts: 2)
    end

    it 'writes the clinic into the column of the attempt that was filled' do
      expect(subject.header).to include('sess1.approach_number_1.metadata.health_clinic_name',
                                        'sess1.approach_number_2.metadata.health_clinic_name')
      expect(cell('sess1.approach_number_2.metadata.health_clinic_name').last).to eq('Clinic A')
      expect(cell('sess1.approach_number_2.metadata.health_system_name').last).to eq('System A')
    end
  end
end
