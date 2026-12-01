# frozen_string_literal: true

class Ability
  include CanCan::Ability

  def initialize(user)
    alias_action :move, to: :update
    return if user.blank? || !user.active?

    if user.admin?
      can :manage, :all
      cannot :destroy, :all
      can :destroy, [Article, ArticleFile, Image, ArticleImage]
      return
    end

    # Vorerst sehen und bearbeiten alle Redakteure alles. Löschen nur Artikel, Textfassungen und Bilder.
    can %i[read create update], Issue
    can %i[read create update destroy], Article
    can %i[read create destroy], ArticleFile
    can %i[read create update destroy], Image
    can %i[read create], ImageVersion
    can %i[create update destroy], ArticleImage
    can :change_password, User, id: user.id
  end
end
