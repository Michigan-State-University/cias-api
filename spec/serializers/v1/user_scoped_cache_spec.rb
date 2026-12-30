# frozen_string_literal: true

require 'rails_helper'

RSpec.describe UserScopedCache do
  let(:store) { ActiveSupport::Cache::MemoryStore.new }
  let(:researcher) { create(:user, :confirmed, :researcher) }
  let(:other_user) { create(:user, :confirmed, :researcher) }
  let(:intervention) { create(:intervention, user: researcher) }

  def serialize(serializer, user)
    serializer.new(intervention, params: { current_user_id: user.id, starred_interventions_ids: [], ra_interventions_ids: [] }).serializable_hash
  end

  def cached_keys
    store.instance_variable_get(:@data).keys
  end

  [V1::InterventionSerializer, V1::SimpleInterventionSerializer].each do |serializer|
    context "with #{serializer}" do
      before { allow(serializer).to receive(:cache_store_instance).and_return(store) }

      it 'caches a separate entry for each user' do
        serialize(serializer, researcher)
        serialize(serializer, other_user)

        expect(cached_keys).to contain_exactly(
          "#{serializer.user_cache_namespace(researcher.id)}:#{intervention.cache_key}",
          "#{serializer.user_cache_namespace(other_user.id)}:#{intervention.cache_key}"
        )
      end

      it "clears the user's entry with a pattern in the namespace it was written with" do
        serialize(serializer, researcher)
        allow(store).to receive(:delete_matched)

        serializer.clear_user_cache(researcher.id, intervention)

        namespace = serializer.user_cache_namespace(researcher.id)
        expect(store).to have_received(:delete_matched).with("intervention/#{intervention.id}-*", namespace: namespace)
        expect(cached_keys).to all(satisfy { |key| File.fnmatch("#{namespace}:intervention/#{intervention.id}-*", key) })
      end
    end
  end
end
