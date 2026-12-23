class MediaBlob < ApplicationRecord
  belongs_to :uploader, class_name: "User"

  validates :content_type, presence: true
  validates :data, presence: true
end
