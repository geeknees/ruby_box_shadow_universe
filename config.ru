require_relative "./shadow_box_middleware"

use ShadowBox

run ->(env) do
  path = env["PATH_INFO"]
  [200, { "content-type" => "text/plain" }, ["OK: #{path}\n"]]
end

