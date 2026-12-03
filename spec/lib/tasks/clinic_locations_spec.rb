# frozen_string_literal: true

RSpec.describe 'clinic_locations:add' do
  let(:clinics) do
    [{ external_id: '1010300004', name: 'Beck Rd Family Medicine', external_name: 'Henry Ford Family Medicine - Beck Rd' }]
  end
  let(:env) { { 'CLINIC_LOCATIONS_JSON' => clinics.to_json, 'CLINIC_LOCATIONS_ACTOR' => 'github-actions run 42' } }

  before { Rails.application.load_tasks if Rake::Task.tasks.empty? }

  around do |example|
    names = %w[CLINIC_LOCATIONS_JSON CLINIC_LOCATIONS_ACTOR DRY_RUN UPDATE_EXISTING]
    previous = names.index_with { |name| ENV.fetch(name, nil) }
    names.each { |name| env.key?(name) ? ENV[name] = env[name] : ENV.delete(name) }
    example.run
  ensure
    previous.each { |name, value| value.nil? ? ENV.delete(name) : ENV[name] = value }
  end

  def invoke
    task = Rake::Task['clinic_locations:add']
    task.reenable
    task.invoke
  end

  it 'creates the clinics, records who did it and prints a summary' do
    expect { invoke }.to output(/created=1 .* \(saved\)/).to_stdout

    clinic = ClinicLocation.find_by(external_id: '1010300004')
    expect(clinic.audits.last).to have_attributes(action: 'create', username: 'github-actions run 42')
  end

  %w[1 true yes].each do |value|
    context "with DRY_RUN=#{value}" do
      let(:env) { super().merge('DRY_RUN' => value) }

      it 'saves nothing' do
        expect { invoke }.to output(/dry run, nothing saved/).to_stdout
        expect(ClinicLocation.count).to eq(0)
      end
    end
  end

  %w[0 false].each do |value|
    context "with DRY_RUN=#{value}" do
      let(:env) { super().merge('DRY_RUN' => value) }

      it 'saves' do
        expect { invoke }.to output(/\(saved\)/).to_stdout
        expect(ClinicLocation.count).to eq(1)
      end
    end
  end

  context 'without CLINIC_LOCATIONS_JSON' do
    let(:env) { { 'CLINIC_LOCATIONS_ACTOR' => 'github-actions run 42' } }

    it 'exits with a failure naming the missing variable' do
      expect { invoke }.to raise_error(SystemExit) { |error| expect(error.status).to eq(1) }
        .and output(/clinic_locations: key not found: "CLINIC_LOCATIONS_JSON"/).to_stderr
    end
  end

  context 'when a clinic exists with different details' do
    before do
      ClinicLocation.create!(external_id: '1010300004', name: 'Old name', external_name: 'Henry Ford Family Medicine - Beck Rd', department: '')
    end

    %w[1 true YES].each do |value|
      context "with UPDATE_EXISTING=#{value}" do
        let(:env) { super().merge('UPDATE_EXISTING' => value) }

        it 'updates it' do
          expect { invoke }.to output(/updated=1 .* \(saved\)/).to_stdout
          expect(ClinicLocation.find_by(external_id: '1010300004').name).to eq('Beck Rd Family Medicine')
        end
      end
    end

    %w[0 no nope].each do |value|
      context "with UPDATE_EXISTING=#{value}" do
        let(:env) { super().merge('UPDATE_EXISTING' => value) }

        it 'reports a conflict and changes nothing' do
          expect { invoke }.to raise_error(SystemExit) { |error| expect(error.status).to eq(1) }
            .and output(/conflict=1 .* \(nothing saved\)/).to_stdout
          expect(ClinicLocation.find_by(external_id: '1010300004').name).to eq('Old name')
        end
      end
    end
  end

  context 'when a clinic is invalid' do
    let(:clinics) { [{ external_id: '1', name: 'A' }] }

    it 'exits with a failure' do
      expect { invoke }.to raise_error(SystemExit) { |error| expect(error.status).to eq(1) }
        .and output(/missing external_name/).to_stdout
    end
  end

  context 'when the input is not JSON' do
    let(:env) { super().merge('CLINIC_LOCATIONS_JSON' => '[{"external_id": "1", "name": "Secret Clinic", ') }

    it 'exits with a failure without echoing the input' do
      expect { invoke }.to raise_error(SystemExit) { |error| expect(error.status).to eq(1) }
        .and output(/\Aclinic_locations: CLINIC_LOCATIONS_JSON is not valid JSON\n\z/).to_stderr
    end
  end
end
