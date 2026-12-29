# frozen_string_literal: true

class Rack::Attack
  ### Configure Cache ###

  # If you don't want to use Rails.cache (Rack::Attack's default), then
  # configure it here.
  #
  # Note: The store is only used for throttling (not blocklisting and
  # safelisting). It must implement .increment and .write like
  # ActiveSupport::Cache::Store

  # Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new

  ### Throttle Spammy Clients ###

  # If any single client IP is making tons of requests, then they're
  # probably malicious or a poorly-configured scraper. Either way, they
  # don't deserve to hog all of the app server's CPU. Cut them off!
  #
  # Note: If you're serving assets through rack, those requests may be
  # counted by rack-attack and this throttle may be activated too
  # quickly. If so, enable the condition to exclude them from tracking.

  # Throttle all requests by IP (60rpm)
  #
  # Key: "rack::attack:#{Time.now.to_i/:period}:req/ip:#{req.ip}"
  # throttle('req/ip', limit: 100, period: 1.minute) do |req|
  #   req.ip unless req.path.starts_with?('/assets')
  # end

  ### Prevent Brute-Force Login Attacks ###

  # The most common brute-force login attack is a brute-force password
  # attack where an attacker simply tries a large number of emails and
  # passwords to see if any credentials match.
  #
  # Another common method of attack is to use a swarm of computers with
  # different IPs to try brute-forcing a password for a specific account.

  ### Prevent Patient Enumeration Through The EHR Verification Endpoints ###
  # The per-account limit is `rate_limit` in V1::Ehr::PatientDetailsController.
  # Both actions and both paths share one count, so alternating them doesn't double the budget.
  throttle('ehr/verify/ip', limit: 10, period: 1.minute) do |req|
    # The router drops trailing and repeated slashes and accepts any format suffix (.json, .j-s, .%7E).
    # normalize_path is a private Rails helper; the throttle specs fail if a Rails upgrade changes it.
    path = ActionDispatch::Journey::Router::Utils.normalize_path(req.path)
    req.ip if req.post? && path.match?(%r{\A/v1/(?:ehr|henry_ford)/verify(?:_by_code)?(?:\.[^/]+)?\z})
  end

  # Throttle POST requests to /login by IP address
  #
  # Key: "rack::attack:#{Time.now.to_i/:period}:logins/ip:#{req.ip}"
  throttle('logins/ip', limit: 5, period: 20.seconds) do |req|
    req.ip if req.path == '/v1/auth/sign_in' && req.post?
  end

  # Throttle POST requests to /login by email param
  #
  # Key: "rack::attack:#{Time.now.to_i/:period}:logins/email:#{normalized_email}"
  #
  # Note: This creates a problem where a malicious user could intentionally
  # throttle logins for another user and force their login requests to be
  # denied, but that's not very common and shouldn't happen to you. (Knock
  # on wood!)
  throttle('logins/email', limit: 10, period: 20.seconds) do |req|
    if req.path == '/v1/auth/sign_in' && req.post?
      # Normalize the email, using the same logic as your authentication process, to
      # protect against rate limit bypasses. Return the normalized email if present, nil otherwise.
      req.params['email'].to_s.downcase.gsub(/\s+/, '').presence
    end
  end

  SMS_CAMPAIGN_WRITE_PATH = %r{\A/v1/interventions/[^/]+/predefined_participants/sms_campaigns(?:/[^/]+/cancel)?(?:\.\w+)?\z}

  self.throttled_response_retry_after_header = true

  throttle('sms_campaigns/ip', limit: ->(_req) { Settings.sms_campaigns.throttle_ip_per_minute }, period: 1.minute) do |req|
    req.ip if req.post? && SMS_CAMPAIGN_WRITE_PATH.match?(req.path)
  end

  PARTICIPANT_UPLOAD_PATH = %r{\A/v1/user_sessions/[^/]+/participant_uploads(?:/presign)?(?:\.[^/]+)?\z}

  throttle('participant_uploads/user', limit: ->(_req) { Settings.participant_uploads.throttle_per_minute }, period: 1.minute) do |req|
    req.get_header('HTTP_UID').presence || req.ip if req.post? && PARTICIPANT_UPLOAD_PATH.match?(req.path)
  end

  PARTICIPANT_UPLOAD_READ_PATH = %r{\A/v1/participant_uploads/[^/]+/file(?:\.[^/]+)?\z}

  throttle('participant_uploads/download', limit: ->(_req) { Settings.participant_uploads.download_throttle_per_minute }, period: 1.minute) do |req|
    req.get_header('HTTP_UID').presence || req.ip if req.get? && PARTICIPANT_UPLOAD_READ_PATH.match?(req.path)
  end

  ### Custom Throttle Response ###

  # By default, Rack::Attack returns an HTTP 429 for throttled responses,
  # which is just fine.
  #
  # If you want to return 503 so that the attacker might be fooled into
  # believing that they've successfully broken your app (or you just want to
  # customize the response), then uncomment these lines.
  # self.throttled_response = lambda do |env|
  #  [ 503,  # status
  #    {},   # headers
  #    ['']] # body
  # end
  #

  # Block suspicious requests for '/etc/password' or wordpress specific paths.
  # After 3 blocked requests in 10 minutes, block all requests from that IP for 5 minutes.
  # rubocop:disable Performance/StringInclude, Layout/MultilineOperationIndentation
  Rack::Attack.blocklist('fail2ban pentesters') do |req|
    # `filter` returns truthy value if request fails, or if it's from a previously banned IP
    # so the request is blocked
    Rack::Attack::Fail2Ban.filter("pentesters-#{req.ip}", maxretry: 3, findtime: 10.minutes, bantime: 5.minutes) do
      # The count for the IP is incremented if the return value is truthy
      CGI.unescape(req.query_string) =~ %r{/etc/passwd} ||
      req.path.include?('/etc/passwd') ||
      req.path.include?('wp-admin') ||
      req.path.include?('wp-login')
    end
  end
  # rubocop:enable Performance/StringInclude, Layout/MultilineOperationIndentation
end

ActiveSupport::Notifications.subscribe(/rack_attack/) do |name, start, finish, request_id, payload|
  request = payload[:request]

  Rails.logger.info(<<~LOG)
    Name: #{name}
    Start: #{start}
    Finish: #{finish}
    RequestID: #{request_id}

    path: #{request.path},
    remote_ip: #{request.ip}
    USER AGENT: #{request.env['HTTP_USER_AGENT']}
  LOG
end
