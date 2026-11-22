# frozen_string_literal: true

FactoryBot.define do
  factory :user do
    sequence(:name) { |n| "Redakteurin #{n}" }
    sequence(:email_address) { |n| "redaktion#{n}@example.com" }
    password { 'geheim123' }

    trait :admin do
      admin { true }
    end
  end

  factory :issue do
    sequence(:title) { |n| "Dorfbote #{n}/2027" }
  end

  factory :article do
    issue
    created_by factory: :user
    title { 'Neues vom Sportplatz' }
  end

  factory :article_file do
    article
    user
    note { 'Version 1' }
    file { Rack::Test::UploadedFile.new(Rails.root.join('spec/fixtures/files/artikel.docx')) }
  end

  factory :image do
    article
    created_by factory: :user
    photographer { 'Erika Mustermann' }
    caption { 'Spielszene' }

    transient do
      file_name { 'gross.jpg' }
    end

    after(:build) do |image, context|
      image.image_versions.build(
        user: image.created_by,
        file: Rack::Test::UploadedFile.new(Rails.root.join("spec/fixtures/files/#{context.file_name}"), 'image/jpeg'),
      )
    end
  end

  factory :image_version do
    image
    user
    file { Rack::Test::UploadedFile.new(Rails.root.join('spec/fixtures/files/gross.jpg'), 'image/jpeg') }
  end
end
