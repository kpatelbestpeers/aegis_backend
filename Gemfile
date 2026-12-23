source "https://rubygems.org"

ruby ">= 3.2.0"

gem "rails", "~> 8.0.0"
gem "pg", "~> 1.5"
gem "puma", ">= 5.0"
gem "redis", "~> 5.3.0"
gem "connection_pool", "~> 2.4.1"

# Cryptographic libraries for Ed25519 & zero-knowledge / signature checks
gem "ed25519", "~> 1.3"
gem "rbnacl", "~> 7.1"
gem "argon2", "~> 2.3"
gem "bcrypt", "~> 3.1.7"
gem "jwt", "~> 2.7"

gem "rack-cors"
gem "solid_queue"
gem "solid_cache"

group :development, :test do
  gem "debug", platforms: %i[ mri windows ]
  gem "rspec-rails", "~> 7.0"
  gem "factory_bot_rails"
  gem "faker"
end

group :test do
  gem "simplecov", require: false
end
