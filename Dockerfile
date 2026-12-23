# syntax=docker/dockerfile:1
FROM ruby:3.3.0-slim as base

WORKDIR /rails

# Install base packages
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y \
    build-essential \
    curl \
    libpq-dev \
    libsodium-dev \
    pkg-config \
    git && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

# Set production/development environment
ENV RAILS_ENV="development" \
    BUNDLE_PATH="/usr/local/bundle"

# Install application gems
COPY Gemfile ./
RUN bundle install

# Copy application code
COPY . .

# Expose server port and action cable
EXPOSE 3000

# Start Puma by default
CMD ["bundle", "exec", "puma", "-C", "config/puma.rb"]
