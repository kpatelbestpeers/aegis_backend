class SignalingChannel < ApplicationCable::Channel
  def subscribed
    room_id = params[:room_id]
    if room_id.present?
      stream_from "signaling_room_#{room_id}"
      ActionCable.server.broadcast("signaling_room_#{room_id}", {
        type: "peer_joined",
        peer_id: current_user.id,
        peer_name: current_user.nickname.presence || current_user.username || "Peer",
        timestamp: Time.current.iso8601
      })
    else
      reject
    end
  end

  def unsubscribed
    room_id = params[:room_id]
    if room_id.present?
      ActionCable.server.broadcast("signaling_room_#{room_id}", {
        type: "peer_left",
        peer_id: current_user.id
      })
    end
    stop_all_streams
  end

  def peer_ready(_data = {})
    room_id = params[:room_id]
    ActionCable.server.broadcast("signaling_room_#{room_id}", {
      type: "peer_ready",
      peer_id: current_user.id,
      peer_name: current_user.nickname.presence || current_user.username || "Peer",
      timestamp: Time.current.iso8601
    })
  end

  def call_hangup(_data = {})
    room_id = params[:room_id]
    ActionCable.server.broadcast("signaling_room_#{room_id}", {
      type: "peer_left",
      peer_id: current_user.id
    })
  end

  def peer_media_state(data)
    room_id = params[:room_id]
    ActionCable.server.broadcast("signaling_room_#{room_id}", {
      type: "peer_media_state",
      peer_id: current_user.id,
      video_enabled: ActiveModel::Type::Boolean.new.cast(data["video_enabled"]),
      audio_enabled: ActiveModel::Type::Boolean.new.cast(data["audio_enabled"])
    })
  end

  # WebRTC SDP Offer
  def offer(data)
    broadcast_to_peer(data["target_peer_id"], {
      type: "offer",
      sender_id: current_user.id,
      sender_name: current_user.nickname.presence || current_user.username || "Peer",
      sdp: data["sdp"]
    })
  end

  # WebRTC SDP Answer
  def answer(data)
    broadcast_to_peer(data["target_peer_id"], {
      type: "answer",
      sender_id: current_user.id,
      sdp: data["sdp"]
    })
  end

  # WebRTC ICE Candidate
  def ice_candidate(data)
    broadcast_to_peer(data["target_peer_id"], {
      type: "ice_candidate",
      sender_id: current_user.id,
      candidate: data["candidate"]
    })
  end

  # Spatial 2D Avatar Position Updates for Proximity Audio & Whisper Sub-rooms
  def spatial_update(data)
    room_id = params[:room_id]
    ActionCable.server.broadcast("signaling_room_#{room_id}", {
      type: "spatial_position",
      peer_id: current_user.id,
      x: data["x"],
      y: data["y"],
      is_whispering: data["is_whispering"] || false,
      timestamp: Time.current.to_f
    })
  end

  # Synchronized Picture-in-Picture Co-Browsing / Shared Canvas Vector Events
  def cobrowse_sync(data)
    room_id = params[:room_id]
    ActionCable.server.broadcast("signaling_room_#{room_id}", {
      type: "cobrowse_event",
      peer_id: current_user.id,
      action: data["action"],
      payload: data["payload"]
    })
  end

  private

  def broadcast_to_peer(target_peer_id, message_data)
    room_id = params[:room_id]
    ActionCable.server.broadcast("signaling_room_#{room_id}", message_data.merge(target_peer_id: target_peer_id))
  end
end
