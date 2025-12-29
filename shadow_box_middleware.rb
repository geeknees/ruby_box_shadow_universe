# frozen_string_literal: true

require "rack"

class ShadowBox
  def initialize(app)
    @app = app

    unless Ruby::Box.enabled?
      raise "Ruby::Box is disabled. Run with RUBY_BOX=1 (e.g. RUBY_BOX=1 bundle exec rackup)."
    end

    @box = Ruby::Box.new
    # load は「そのファイルを箱の中で読み込む」用途に使える（require/require_relative/load が利用可能）
    @box.load(File.expand_path("shadow_logic.rb", __dir__))
  end

  def call(env)
    status, headers, body = @app.call(env)

    safe_env = pick_env(env)
    chunks = []

    new_body = Enumerator.new do |y|
      begin
        body.each do |chunk|
          chunks << chunk
          y << chunk
        end
      ensure
        body.close if body.respond_to?(:close)
        shadow_async(status, headers, chunks.join, safe_env)
      end
    end

    [status, headers, new_body]
  end

  private

  def pick_env(env)
    # Rack env は巨大 & IO を含むので、ネタ生成に必要な最低限だけ箱に渡す
    keys = %w[
      REQUEST_METHOD PATH_INFO QUERY_STRING rack.url_scheme
      HTTP_USER_AGENT HTTP_ACCEPT HTTP_ACCEPT_LANGUAGE
      REMOTE_ADDR SERVER_NAME SERVER_PORT
    ]
    keys.to_h { |k| [k, env[k]] }.compact
  end

  def shadow_async(status, headers, body_str, safe_env)
    Thread.new do
      begin
        alt = @box::ShadowLogic.call(status, headers, body_str, safe_env)
        log_diff(status, headers, body_str, alt)
      rescue => e
        warn "[shadow_box] error: #{e.class}: #{e.message}"
      end
    end
  end

  def log_diff(status, headers, body_str, alt)
    alt_status, alt_headers, alt_body = alt

    diff = []
    add_diff(diff, "status", status, alt_status)

    add_diff(diff, "x-shadow-universe",
             headers["x-shadow-universe"],
             alt_headers["x-shadow-universe"])

    add_diff(diff, "body(bytes)",
             body_str.bytesize,
             alt_body.to_s.bytesize)

    if diff.empty?
      warn "[shadow_box] ✅ same universe"
    else
      warn "[shadow_box] 🌚 alternate universe detected: #{diff.join(', ')}"
      warn "[shadow_box] x-shadow-universe #{alt_headers['x-shadow-universe']}" if alt_headers["x-shadow-universe"]
      warn "[shadow_box] outside: Time.now=#{Time.now.iso8601} rand=#{rand(36)}"
      warn "[shadow_box] inside : (computed per-request in alt_body)"
      warn "[shadow_box] #{alt_body}"
    end
  end

  def add_diff(diff, label, before, after)
    return if before == after
    diff << "#{label}: #{before.inspect} -> #{after.inspect}"
  end
end

