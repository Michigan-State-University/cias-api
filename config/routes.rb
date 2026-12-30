# frozen_string_literal: true

if ENV['SIDEKIQ_WEB_INTERFACE'] == '1'
  require 'sidekiq/web'
  Sidekiq::Web.use ActionDispatch::Cookies
  Sidekiq::Web.use ActionDispatch::Session::CookieStore, key: '_interslice_session'
end

Rails.application.routes.draw do
  root to: proc { [200, { 'content-type' => 'application/json' }, [{ message: 'system operational' }.to_json]] }

  get 'api/health', to: 'health#show'

  namespace :v1 do
    mount_devise_token_auth_for 'User', at: 'auth', controllers: {
      confirmations: 'v1/auth/confirmations',
      invitations: 'v1/users/invitations',
      passwords: 'v1/auth/passwords',
      registrations: 'v1/auth/registrations',
      sessions: 'v1/auth/sessions'
    }

    scope :auth do
      get 'ping', to: '/v1#ping'
    end

    concern :narrator_changeable do |options|
      member do
        resources :change_narrator,
                  only: %i[create],
                  param: :object_id,
                  defaults: options,
                  as: "#{options[:_as] || options[:_model].tableize}_narrator",
                  controller: 'narrator'
      end
    end

    scope :users do
      put 'send_sms_token', to: 'users#send_sms_token'
      patch 'verify_sms_token', to: 'users#verify_sms_token'
      patch 'confirm_logging_code', to: 'users#confirm_logging_code'
      patch 'confirm_terms', to: 'users#confirm_terms'
      get 'researchers', to: 'users#researchers'
      scope module: 'users' do
        resource :invitations, only: %i[edit update]
        resources :invitations, only: %i[index create destroy]
        post 'invitations/resend', to: 'invitations#resend', as: 'resend_invitation'
      end
    end
    resources :users, only: %i[index show update destroy] do
      scope module: 'users' do
        resource :avatars, only: %i[create destroy]
      end
    end
    # Old path for the V1::Ehr actions below; /v1/henry_ford/* stays for one release.
    namespace :henry_ford, module: 'ehr' do
      post 'verify', to: 'patient_details#verify'
      post 'verify_by_code', to: 'patient_details#verify_by_code'
      resources :clinic_locations, only: :index
    end
    namespace :ehr do
      post 'verify', to: 'patient_details#verify'
      post 'verify_by_code', to: 'patient_details#verify_by_code'
      resources :clinic_locations, only: :index
    end

    resources :preview_session_users, only: :create
    resources :tags, only: :index
    resources :folders, only: %i[index create update destroy]

    post 'interventions/import', to: 'interventions/transfers#import', as: :import_intervention
    post 'interventions/:id/export', to: 'interventions/transfers#export', as: :export_intervention
    get 'interventions/:intervention_id/csv_attachment', to: 'interventions/answers#csv_attachment', as: :fetch_protected_csv
    resources :interventions, only: %i[index show create update] do
      concerns :narrator_changeable, _model: 'Intervention'
      post 'clone', on: :member
      post 'export', on: :member
      post 'generate_conversations_transcript', on: :member
      get 'generated_conversations_transcript', on: :member
      post 'test_link', on: :member
      delete 'user_data', to: 'interventions#clear_user_data', on: :member
      scope module: 'interventions' do
        resources :sms_campaigns, only: %i[index create], path: 'predefined_participants/sms_campaigns',
                                  module: 'predefined_participants' do
          get 'meta', on: :collection
          post 'cancel', on: :member
        end
        resources :predefined_participants do
          post 'send_sms_invitation', on: :member
          post 'send_email_invitation', on: :member
          post 'bulk_create', on: :collection
        end
        resources :answers, only: %i[index]
        resources :invitations, only: %i[index create destroy] do
          get 'resend', on: :member
        end
        resources :accesses, only: %i[index create destroy]
        resources :files, only: %i[create destroy]
        resources :short_links, only: %i[create index]
        resources :collaborators, only: %i[create index destroy update]
        get 'permission', to: 'collaborators#show'
        post 'star', to: 'stars#create', as: :create_star
        delete 'star', to: 'stars#destroy', as: :destroy_star
        resource :folder, only: %i[update destroy]
        resources :tags, only: %i[destroy] do
          post 'assign', on: :collection
        end
      end
      post 'sessions/:id/duplicate', to: 'sessions#duplicate', as: :duplicate_session
      patch 'sessions/position', to: 'sessions#position'
      patch 'sessions/update_all_schedules', to: 'sessions#update_all_schedules'
      post 'translate', to: 'translations/translations#translate_intervention', on: :member
      resources :sessions, only: %i[index show create update destroy] do
        concerns :narrator_changeable, _model: 'Session'
      end
      resources :navigator_invitations, only: %i[index destroy create], controller: '/v1/live_chat/navigators/invitations'
    end

    scope 'interventions/:interventions_id', as: 'intervention' do
      scope module: 'interventions' do
        resource :logo, only: %i[create destroy update]
      end
    end

    post 'sessions/:id/clone', to: 'sessions#clone', as: :clone_session
    get 'sessions/:id/variables/(:question_id)', to: 'sessions#session_variables', as: :fetch_variables
    get 'sessions/:id/reflectable_questions', to: 'sessions#reflectable_questions', as: :fetch_reflectable_questions
    scope 'sessions/:session_id', as: 'session' do
      post 'question_group/duplicate_here', to: 'question_groups#duplicate_here', as: :duplicate_question_groups_with_structure
      patch 'questions/move', to: 'questions#move', as: :move_question
      delete 'delete_questions', to: 'questions#destroy'
      scope module: 'sessions' do
        resources :sms_plans, only: :index
        resources :report_templates, only: %i[index show create update destroy] do
          delete :remove_logo
          delete :remove_cover_letter_custom_logo
          post :duplicate
        end
      end
      resources :question_groups, only: %i[index show create update destroy] do
        member do
          patch :questions_change
          post :clone
          post :share
        end
        patch :position, on: :collection
      end
    end

    scope module: 'sms_plans' do
      scope 'sms_plans/:sms_plan_id', as: :sms_plan do
        delete 'no_formula_attachment', to: 'no_formula_attachments#delete'
        resources :variants do
          member do
            delete 'attachment', to: 'variants/attachments#delete'
          end
        end
        patch 'move_variants', to: 'variants#move'
        scope module: 'alert_phones' do
          resources :phones, only: %i[create update destroy], path: '/alert_phones/'
        end
      end
    end

    scope module: :report_templates do
      scope 'report_templates/:report_template_id', as: :report_template do
        resources :sections, only: %i[index show create update destroy]
        patch 'move_sections', to: 'sections#move', as: :move_sections
        resource :generate_pdf_preview, only: :create
      end

      scope module: :sections do
        scope 'report_templates/sections/:section_id', as: :report_template_section do
          resources :variants, only: %i[index show create update destroy] do
            delete :remove_image
          end
          patch 'move_variants', to: 'variants#move', as: :move_variants
        end
      end
    end

    resources :question_groups, only: [] do
      resources :questions, only: %i[index show create update]
    end

    post 'questions/:id/clone', to: 'questions#clone', as: :clone_question
    post 'questions/share', to: 'questions#share', as: :share_questions
    scope 'questions/:question_id', as: 'question' do
      scope module: 'questions' do
        resource :images, only: %i[create destroy update]
        resource :answer_images, only: %i[create]
        delete 'answer_images/:answer_id', to: 'answer_images#destroy', as: :destroy_answer_image
        patch 'answer_images/:answer_id', to: 'answer_images#update', as: :update_answer_image
      end
    end

    post 'question_groups/share_externally', to: 'question_groups#share_externally'
    post 'question_groups/duplicate_internally', to: 'question_groups#duplicate_internally'
    get 'calendar_data', to: 'tlfb/days#index', as: :calendar_data

    resources :user_interventions, only: %i[index show create]

    resources :user_sessions, only: %i[create] do
      resources :questions, only: %i[index], module: 'user_sessions'
      get 'previous_question', to: 'user_sessions/questions#previous'
      resources :answers, only: %i[index show create], module: 'user_sessions'
      resources :participant_uploads, only: %i[index show create destroy], module: 'user_sessions' do
        post :presign, on: :collection
      end
      patch 'quick_exit', to: 'user_sessions#quick_exit'
    end
    get 'participant_uploads/config', to: 'participant_uploads#upload_config', as: :participant_uploads_config
    get 'participant_uploads/:id/file', to: 'participant_uploads#file', as: :participant_upload_file
    get 'participant_uploads/:id', to: 'participant_uploads#show', as: :participant_upload
    get 'user_sessions', to: 'user_sessions#show'
    post 'fetch_or_create_user_sessions', to: 'user_sessions#show_or_create'

    namespace :tlfb do
      resources :events, only: %i[destroy create update]
      resources :consumption_results, only: %i[create update]
    end

    resources :teams, only: %i[index show create update destroy] do
      delete :remove_team_member
      scope module: 'teams' do
        resources :invitations, only: :create
      end
    end
    get 'team_invitations/confirm', to: 'teams/invitations#confirm', as: :team_invitations_confirm

    post :phonetic_preview, to: 'audio#create'
    post :recreate_audio, to: 'audio#recreate'
    post :regenerate_audio, to: 'audio#regenerate'
    resources :sms_plans do
      post 'clone', on: :member
    end

    resources :sms_links, only: %i[index create]

    resources :organizations, controller: :organizations do
      scope module: 'organizations' do
        get 'charts_data/generate', to: 'charts_data/charts_data#generate_charts_data'
        get 'charts_data/:chart_id/generate', to: 'charts_data/charts_data#generate_chart_data', as: :chart_data_generate
        post 'invitations/invite_organization_admin', to: 'invitations#invite_organization_admin'
        post 'invitations/invite_intervention_admin', to: 'invitations#invite_intervention_admin'
        scope module: 'dashboard_sections' do
          resources :dashboard_sections, only: %i[index show create update destroy], controller: :dashboard_sections do
            patch :position, to: 'dashboard_sections#position', on: :collection
          end
        end
        resources :interventions, only: :index, controller: :interventions
      end
    end
    get 'organization_invitations/confirm', to: 'organizations/invitations#confirm',
                                            as: :organization_invitations_confirm

    resources :health_systems, controller: :health_systems do
      scope module: 'health_systems' do
        post 'invitations/invite_health_system_admin', to: 'invitations#invite_health_system_admin'
      end
    end
    get 'health_system_invitations/confirm', to: 'health_systems/invitations#confirm',
                                             as: :health_system_invitations_confirm

    resources :health_clinics, controller: :health_clinics do
      scope module: 'health_clinics' do
        post 'invitations/invite_health_clinic_admin', to: 'invitations#invite_health_clinic_admin'
      end
    end
    get 'health_clinic_invitations/confirm', to: 'health_clinics/invitations#confirm',
                                             as: :health_clinic_invitations_confirm

    resources :generated_reports, only: :index
    resources :downloaded_reports, only: :create

    scope module: :google_tts do
      resources :languages, only: :index do
        resources :voices, only: :index
      end
    end

    namespace :google do
      resources :languages, only: :index do
        resources :voices, only: :index
      end
    end

    resources :dashboard_sections, only: [], controller: :dashboard_sections do
      resources :charts, only: [], controller: :charts do
        patch :position, to: 'charts#position', on: :collection
      end
    end

    resources :charts, controller: :charts
    post 'charts/:id/clone', to: 'charts#clone', as: :clone_chart
    post 'charts/:id/regenerate', to: 'charts#regenerate', as: :regenerate_chart

    get 'show_website_metadata', to: 'external_links#show_website_metadata', as: :show_website_metadata

    namespace :cat_mh do
      resources :languages, controller: :languages, only: :index do
        resources :voices, controller: :voices, only: :index
      end
      resources :time_frames, controller: :time_frames, only: :index
      resources :test_types, controller: :test_types, only: :index
      resources :populations, controller: :populations, only: :index
      get 'available_test_types', to: 'test_types#available_tests'
    end

    namespace :live_chat do
      resources :conversations, only: %i[index create] do
        post 'generate_transcript', controller: '/v1/live_chat/conversations'
        resources :messages, only: %i[index], controller: 'conversations/messages'
      end

      scope '/intervention/:id', as: :intervention do
        resources :navigators, controller: 'interventions/navigators', only: %i[index destroy create], param: :navigator_id
        resource :navigator_setup, only: %i[show update], controller: 'interventions/navigator_setups'
        resource :navigator_tab, only: %i[show], controller: 'navigators/tabs'
        resource :navigator_helping_materials, only: %i[show], controller: 'navigators/helping_materials'
        namespace :navigator_setups do
          resources :links, only: %i[create update destroy], param: :link_id,
                            controller: '/v1/live_chat/interventions/links'
          resources :files, only: %i[create destroy], controller: '/v1/live_chat/interventions/files', param: :file_id
        end
      end

      namespace :navigators do
        scope :invitations do
          get 'confirm', to: 'invitations#confirm'
        end
      end
    end

    get 'me', to: 'users#me', as: :get_user_details
    post 'short_links/verify', as: :verify_short_links, to: '/v1/interventions/short_links#verify'
    get 'jwk-set-1', as: :jwk_set, to: 'epic_on_fhir/jwk_sets#index'
    get '/s/:slug', to: 'links#show', as: :short
    post '/sms/replay', to: 'twillo_message#create', as: :sms_replay
    post 'predefined_participants/verify', to: 'interventions/predefined_participants#verify', as: :verify_predefined_participant
    post 'predefined_participants/:slug/ra_session', to: 'interventions/predefined_participants#ra_session', as: :ra_session_predefined_participant
    get 'user_sessions/:id/ra_show', to: 'user_sessions#ra_show', as: :ra_show_user_session
    post 'sms_links/verify', to: '/v1/sms_links#verify', as: :verify_sms_link
    post 'test_link_tokens/verify', to: 'test_runs/link_tokens#verify', as: :verify_test_link_token
  end

  if Rails.env.development?
    scope 'rails' do
      mount LetterOpenerWeb::Engine, at: '/browse_emails'
    end
  end

  if ENV['SIDEKIQ_WEB_INTERFACE'] == '1'
    scope 'rails' do
      Sidekiq::Web.use Rack::Auth::Basic do |username, password|
        ActiveSupport::SecurityUtils.secure_compare(Digest::SHA256.hexdigest(username), Digest::SHA256.hexdigest(ENV.fetch('SIDEKIQ_USERNAME', nil))) &
          ActiveSupport::SecurityUtils.secure_compare(Digest::SHA256.hexdigest(password), Digest::SHA256.hexdigest(ENV.fetch('SIDEKIQ_PASSWORD', nil)))
      end
      mount Sidekiq::Web => '/workers'
    end
  end
  mount ActionCable.server => '/cable'
end
