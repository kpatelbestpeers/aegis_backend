require "redis"

class PresenceService
  PRESENCE_TTL_SECONDS = 90
  KEY_PREFIX = "aegis:presence:user:"

  def self.mark_online(user_id, connection_id = "default")
    return false if user_id.blank?

    now = Time.current.to_i
    key = redis_key(user_id)
    was_online = online?(user_id)

    with_store do |redis|
      if redis
        prune_expired!(redis, key, now)
        redis.hset(key, connection_id.to_s, now)
        redis.expire(key, PRESENCE_TTL_SECONDS * 2)
      else
        memory_store[user_id.to_s] ||= {}
        memory_store[user_id.to_s][connection_id.to_s] = now
      end
    end

    broadcast_presence(user_id, true) unless was_online
    true
  end

  def self.mark_offline(user_id, connection_id = nil)
    return false if user_id.blank?

    now = Time.current.to_i
    key = redis_key(user_id)
    still_online = false

    with_store do |redis|
      if redis
        if connection_id.present?
          redis.hdel(key, connection_id.to_s)
          prune_expired!(redis, key, now)
          still_online = redis.hlen(key) > 0
        else
          redis.del(key)
          still_online = false
        end
      else
        if connection_id.present? && memory_store[user_id.to_s]
          memory_store[user_id.to_s].delete(connection_id.to_s)
          memory_store[user_id.to_s].delete_if { |_, ts| now - ts > PRESENCE_TTL_SECONDS }
          still_online = memory_store[user_id.to_s].any?
        else
          memory_store.delete(user_id.to_s)
          still_online = false
        end
      end
    end

    broadcast_presence(user_id, false) unless still_online
    !still_online
  end

  def self.online?(user_id)
    return false if user_id.blank?

    now = Time.current.to_i
    key = redis_key(user_id)

    with_store do |redis|
      if redis
        prune_expired!(redis, key, now)
        redis.hlen(key) > 0
      else
        conns = memory_store[user_id.to_s]
        return false unless conns

        conns.delete_if { |_, ts| now - ts > PRESENCE_TTL_SECONDS }
        conns.any?
      end
    end
  end

  def self.statuses_for(user_ids)
    Array(user_ids).each_with_object({}) do |uid, acc|
      clean_id = uid.to_s.strip
      next if clean_id.empty?

      acc[clean_id] = online?(clean_id)
    end
  end

  def self.broadcast_presence(user_id, is_online)
    ActionCable.server.broadcast("presence_updates", {
      type: "presence_update",
      user_id: user_id.to_s,
      online: is_online,
      timestamp: Time.current.iso8601
    })
  rescue => e
    Rails.logger.warn("[PresenceService] Broadcast failed: #{e.message}")
  end

  class << self
    private

    def redis_key(user_id)
      "#{KEY_PREFIX}#{user_id}"
    end

    def prune_expired!(redis, key, now)
      entries = redis.hgetall(key)
      expired = entries.select { |_, ts| now - ts.to_i > PRESENCE_TTL_SECONDS }.keys
      redis.hdel(key, expired) if expired.any?
    end

    def with_store
      return yield(nil) if Rails.env.test?

      redis = Redis.new(url: ENV.fetch("REDIS_URL", "redis://localhost:6379/1"))
      yield(redis)
    rescue => e
      Rails.logger.warn("[PresenceService] Redis unavailable, falling back to memory: #{e.message}")
      yield(nil)
    ensure
      redis&.close
    end

    def memory_store
      @memory_store ||= {}
    end
  end
end
