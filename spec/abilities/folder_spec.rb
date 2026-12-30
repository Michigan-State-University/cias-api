# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Folder do
  subject(:ability) { Ability.new(user) }

  let_it_be(:organization) { create(:organization) }
  let_it_be(:other_organization) { create(:organization) }

  context 'when user is a researcher' do
    let_it_be(:user) { create(:user, :confirmed, :researcher) }
    let_it_be(:own_folder) { create(:folder, user: user) }
    let_it_be(:other_user_folder) { create(:folder) }
    let_it_be(:organization_folder) { create(:folder, :organization_folder, organization: organization) }

    it { should have_abilities({ manage: true }, own_folder) }
    it { should not_have_abilities(%i[read update destroy], other_user_folder) }
    it { should not_have_abilities(%i[read update destroy], organization_folder) }
  end

  context 'when user is an e_intervention_admin of the organization' do
    let_it_be(:user) { create(:user, :confirmed, :e_intervention_admin, organizable: organization) }
    let_it_be(:own_folder) { create(:folder, user: user) }
    let_it_be(:other_user_folder) { create(:folder) }
    let_it_be(:organization_folder) { create(:folder, :organization_folder, organization: organization) }
    let_it_be(:other_organization_folder) { create(:folder, :organization_folder, organization: other_organization) }

    it { should have_abilities({ manage: true }, own_folder) }
    it { should have_abilities({ read: true }, organization_folder) }
    it { should not_have_abilities(%i[create update destroy], organization_folder) }
    it { should not_have_abilities(%i[read update destroy], other_organization_folder) }
    it { should not_have_abilities(%i[read update destroy], other_user_folder) }
  end

  context 'when user is a team admin' do
    let_it_be(:team) { create(:team) }
    let_it_be(:user) { team.team_admin }
    let_it_be(:team_member) { create(:user, :confirmed, :researcher, team_id: team.id) }
    let_it_be(:own_folder) { create(:folder, user: user) }
    let_it_be(:team_member_folder) { create(:folder, user: team_member) }
    let_it_be(:other_user_folder) { create(:folder) }
    let_it_be(:organization_folder) { create(:folder, :organization_folder, organization: organization) }

    it { should have_abilities({ manage: true }, own_folder) }
    it { should have_abilities({ manage: true }, team_member_folder) }
    it { should not_have_abilities(%i[read update destroy], other_user_folder) }
    it { should not_have_abilities(%i[read update destroy], organization_folder) }
  end

  context 'when user is an admin' do
    let_it_be(:user) { create(:user, :confirmed, :admin) }
    let_it_be(:own_folder) { create(:folder, user: user) }
    let_it_be(:other_user_folder) { create(:folder) }
    let_it_be(:organization_folder) { create(:folder, :organization_folder, organization: organization) }

    it { should have_abilities({ manage: true }, own_folder) }
    it { should have_abilities({ manage: true }, organization_folder) }
    it { should have_abilities({ manage: true }, other_user_folder) }
  end

  context 'when user is a participant' do
    let_it_be(:user) { create(:user, :confirmed, :participant) }
    let_it_be(:other_user_folder) { create(:folder) }
    let_it_be(:organization_folder) { create(:folder, :organization_folder, organization: organization) }

    it { should not_have_abilities(%i[read create update destroy], other_user_folder) }
    it { should not_have_abilities(%i[read create update destroy], organization_folder) }
  end
end
