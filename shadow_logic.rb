# frozen_string_literal: true

# 影世界だけ、Time を固定（Y2K宇宙）
class << Time
  def now
    Time.new(1999, 12, 31, 23, 59, 59, "+09:00")
  end
end

# 影世界だけ、rand を固定（常に2の2の天和）
module Kernel
  private
  def rand(*)
    2
  end
end

# 影世界だけ、I18n をギャル語化（I18n gem不要なミニ実装）
module ShadowI18n
  module_function

  DICT = {
    "hello"  => "こんにちは",
    "bye"    => "ばいばい",
    "ok"     => "OK",
    "error"  => "エラー",
    "coffee" => "コーヒー",
    "teapot" => "急須",
  }.freeze

  def t(key)
    base = DICT.fetch(key.to_s, key.to_s)
    gyaru(base)
  end

  # パスからメッセージキーを決める
  def key_for_path(path)
    case path
    when "/hello"    then "hello"
    when "/bye"    then "bye"
    when "/ok"     then "ok"
    when "/error"  then "error"
    when "/coffee" then "coffee"
    when "/teapot" then "teapot"
    else
      # 未知は path そのものをギャル変換して返す
      path.to_s
    end
  end

  def gyaru(str)
    str
      .gsub("こんにちは", "こんちわ〜⭐️")
      .gsub("ばいばい", "ばいちゅ〜💅")
      .gsub("エラー", "エラたん😭")
      .gsub("OK", "おけまる🙆")
      .gsub("コーヒー", "こーひー☕️✨")
      .gsub("急須", "きゅーす🫖✨")
      .gsub("/", "／") # path をそのまま出す時の見た目調整
  end
end

module ShadowLogic
  module_function

  def call(status, headers, body_str, env)
    method = env["REQUEST_METHOD"] || "GET"
    path   = env["PATH_INFO"]      || "/"

    key = ShadowI18n.key_for_path(path)

    payload = {
      at: Time.now.iso8601,
      rand: rand(36),
      msg: ShadowI18n.t(key),
      orig_bytes: body_str.to_s.bytesize
    }

    alt_headers = (headers || {}).dup
    alt_headers["x-shadow-universe"] = "Y2K+RAND2+GYARU"
    alt_headers["content-type"] ||= "text/plain"

    alt_body = +"--- shadow report ---\n"
    alt_body << "req: #{method} #{path}\n"
    alt_body << "at:  #{payload[:at]}\n"
    alt_body << "rand: #{payload[:rand]}\n"
    alt_body << "say: #{payload[:msg]}\n"
    alt_body << "original bytes: #{payload[:orig_bytes]}\n"

    # 影世界だけ /coffee は 418 にする（おまけ）
    # https://developer.mozilla.org/ja/docs/Web/HTTP/Reference/Status/418
    alt_status = (path == "/coffee") ? 418 : status

    [alt_status, alt_headers, alt_body]
  end
end
