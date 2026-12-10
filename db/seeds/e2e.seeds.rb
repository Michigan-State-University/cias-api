# frozen_string_literal: true

class CreateE2EUsers
  begin
    E2E_VERIFICATION_CODE = ENV.fetch('E2E_VERIFICATION_CODE')
    E2E_PASSWORD = ENV.fetch('E2E_PASSWORD')
    E2E_WORKER_COUNT = ENV.fetch('E2E_WORKER_COUNT').to_i
  rescue KeyError => e
    puts "Error: Required environment variable #{e.key} is not set" # rubocop:disable Rails/Output
    exit 1
  end

  class << self
    def call
      create_e2e_users
    end

    private

    def create_e2e_users
      user_count = E2E_WORKER_COUNT

      e2e_roles.each do |role|
        user_count.times { |i| find_or_create_user("e2e_#{role}_#{i}@example.com", "#{role.titleize}#{i}", [role]) }
      end

      user_count.times do |i|
        create_team_with_member(i)
        create_e_intervention_admin(i)
      end
    end

    def e2e_roles
      %w[admin researcher participant]
    end

    def find_or_create_user(email, last_name, roles)
      User.find_or_create_by!(email: email) do |user|
        user.first_name = 'E2E'
        user.last_name = last_name
        user.email = email
        user.password = E2E_PASSWORD
        user.roles = roles
        user.terms = true
        user.confirm
        user.save!
        user.user_verification_codes.create!(code: E2E_VERIFICATION_CODE, confirmed: true)
        puts "Created e2e user: #{email}" # rubocop:disable Rails/Output
      end
    end

    def create_team_with_member(index)
      admin = find_or_create_user("e2e_team_admin_#{index}@example.com", "TeamAdmin#{index}", %w[researcher])
      team = Team.find_or_create_by!(name: "E2E Team #{index}") { |record| record.team_admin = admin }
      admin.update!(roles: %w[researcher team_admin]) unless admin.role?('team_admin')

      member = find_or_create_user("e2e_team_member_#{index}@example.com", "TeamMember#{index}", %w[researcher])
      member.update!(team_id: team.id) unless member.team_id == team.id
    end

    def create_e_intervention_admin(index)
      organization = Organization.find_or_create_by!(name: "E2E Organization #{index}")
      admin = find_or_create_user("e2e_e_intervention_admin_#{index}@example.com", "EInterventionAdmin#{index}",
                                  %w[researcher e_intervention_admin])

      admin.update!(organizable: organization) if admin.organizable_id.blank?
      EInterventionAdminOrganization.find_or_create_by!(user: admin, organization: organization)
    end
  end
end

CreateE2EUsers.call
