# frozen_string_literal: true

# Cached attributes such as `starred` depend on who is asking, so each user gets their own entries.
module UserScopedCache
  def record_cache_options(options, fieldset, include_list, params)
    return super if params[:current_user_id].blank?

    options.merge(namespace: user_cache_namespace(params[:current_user_id]))
  end

  def user_cache_namespace(user_id)
    "#{cache_store_options[:namespace]}:#{user_id}"
  end

  # Deletes through the same store and namespace the entries were written with, whatever the record's version.
  def clear_user_cache(user_id, record)
    cache_store_instance.delete_matched(record.cache_key.sub(/-[^-]*\z/, '-*'), namespace: user_cache_namespace(user_id))
  end
end
