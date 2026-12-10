# frozen_string_literal: true

FactoryBot.define do
  factory :folder do
    sequence(:name) { |n| "Folder #{n}" }
    association :user, factory: %i[user confirmed researcher]

    trait :organization_folder do
      user { nil }
      association :organization
    end
  end
end
