# frozen_string_literal: true

FactoryBot.define do
  factory :folder_intervention do
    association :folder
    association :intervention
  end
end
