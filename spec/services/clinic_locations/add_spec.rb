# frozen_string_literal: true

RSpec.describe ClinicLocations::Add do
  subject(:result) { described_class.call(entries, dry_run: dry_run, update_existing: update_existing) }

  let(:dry_run) { false }
  let(:update_existing) { false }
  let(:beck_rd) do
    { 'external_id' => '1010300004', 'name' => 'Beck Rd Family Medicine',
      'external_name' => 'Henry Ford Family Medicine - Beck Rd', 'department' => '' }
  end
  let(:entries) { [beck_rd] }

  context 'with a new clinic' do
    it 'creates it and reports the string verification matches against' do
      expect { result }.to change(ClinicLocation, :count).by(1)
      expect(ClinicLocation.find_by(external_id: '1010300004')).to have_attributes(
        name: 'Beck Rd Family Medicine', external_name: 'Henry Ford Family Medicine - Beck Rd', department: ''
      )
      expect(result).not_to be_failed
      expect(result.lines).to eq(['created: 1010300004 "Beck Rd Family Medicine", matches Epic location "henry ford family medicine - beck rd"'])
      expect(result.summary).to eq('clinic_locations: created=1 updated=0 unchanged=0 conflict=0 invalid=0 (saved)')
    end

    it 'strips surrounding whitespace, keeps inner spacing and defaults department to an empty string' do
      entries.first.merge!('name' => '  Beck Rd  ', 'external_name' => " Henry Ford  Beck Rd \n")
      entries.first.delete('department')

      result

      expect(ClinicLocation.last).to have_attributes(name: 'Beck Rd', external_name: 'Henry Ford  Beck Rd', department: '')
    end

    it 'accepts a numeric external_id' do
      entries.first['external_id'] = 1_010_300_004

      result

      expect(ClinicLocation.last.external_id).to eq('1010300004')
    end

    it 'leaves the Epic location ids empty' do
      result

      expect(ClinicLocation.last).to have_attributes(epic_identifier: '', auxiliary_epic_identifier: '')
    end

    it 'keeps a department the entry gives, and puts it in front of the match string' do
      entries.first['department'] = 'HFMC'

      result

      expect(ClinicLocation.last.department).to eq('HFMC')
      expect(result.lines.first).to end_with('matches Epic location "hfmc henry ford family medicine - beck rd"')
    end
  end

  context 'when the clinic exists with the same details' do
    before { ClinicLocation.create!(beck_rd) }

    it 'changes nothing and reports it unchanged' do
      expect { result }.not_to change(ClinicLocation, :count)
      expect(result).not_to be_failed
      expect(result.counts[:unchanged]).to eq(1)
    end
  end

  context 'when the clinic exists with different details' do
    let!(:existing) do
      ClinicLocation.create!(beck_rd.merge('name' => 'Old name', 'auxiliary_epic_identifier' => 'eAux123', 'epic_identifier' => 'eEpic123'))
    end
    let(:new_clinic) do
      { 'external_id' => '1010010178', 'name' => 'SBH FITZGERALD HEALTH CTR',
        'external_name' => 'Henry Ford School Based Health - Fitzgerald High School' }
    end
    let(:entries) { [new_clinic, beck_rd] }

    it 'saves nothing, not even the other clinics, and fails' do
      expect { result }.not_to change(ClinicLocation, :count)
      expect(existing.reload.name).to eq('Old name')
      expect(result).to be_failed
      expect(result.lines.last).to include('conflict: 1010300004', 'name "Old name" -> "Beck Rd Family Medicine"', 'UPDATE_EXISTING')
      expect(result.summary).to end_with('(nothing saved)')
    end

    context 'with update_existing' do
      let(:update_existing) { true }

      it 'updates it without touching the Epic location ids' do
        result

        expect(existing.reload).to have_attributes(name: 'Beck Rd Family Medicine', auxiliary_epic_identifier: 'eAux123',
                                                   epic_identifier: 'eEpic123')
        expect(ClinicLocation.find_by(external_id: '1010010178')).to be_present
        expect(result.counts).to include(created: 1, updated: 1)
        expect(result).not_to be_failed
      end

      it 'keeps a detail the entry leaves out' do
        existing.update!(department: 'HFMC')
        beck_rd.delete('department')

        result

        expect(existing.reload).to have_attributes(name: 'Beck Rd Family Medicine', department: 'HFMC')
      end
    end
  end

  context 'with dry_run' do
    let(:dry_run) { true }

    it 'reports what it would do and saves nothing' do
      expect { result }.not_to change(ClinicLocation, :count)
      expect(result.counts[:created]).to eq(1)
      expect(result).not_to be_failed
      expect(result.summary).to end_with('(dry run, nothing saved)')
    end

    it 'saves nothing when called inside another transaction' do
      ClinicLocation.transaction { result }

      expect(ClinicLocation.count).to eq(0)
    end
  end

  context 'with invalid input' do
    [
      [{ 'not' => 'an array' }, 'expected a non-empty JSON array'],
      [[], 'expected a non-empty JSON array'],
      [['text'], 'clinic 1: expected an object'],
      [[{ 'external_id' => '1', 'name' => 'A' }], 'clinic 1: missing external_name'],
      [[{ 'external_id' => '1', 'name' => 'A', 'external_name' => 'B', 'externalName' => 'B' }], 'clinic 1: unknown keys externalName'],
      [[{ 'external_id' => '1', 'name' => 'A', 'external_name' => 'B', 'auxiliary_epic_identifier' => 'x' }], 'unknown keys auxiliary_epic_identifier'],
      [[{ 'external_id' => '1', 'name' => 'A', 'external_name' => 'B' }, { 'external_id' => '1', 'name' => 'C', 'external_name' => 'D' }],
       'external_id 1 appears 2 times'],
      [[{ 'external_id' => '1', 'name' => 'A', 'external_name' => 'B' }, { 'external_id' => '2', 'name' => 'C' }], 'clinic 2: missing external_name'],
      [[{ 'external_id' => 1_010_300_004.0, 'name' => 'A', 'external_name' => 'B' }], 'clinic 1: external_id must be text'],
      [[{ 'external_id' => '1', 'name' => { 'x' => 1 }, 'external_name' => ['B'] }], 'clinic 1: name, external_name must be text'],
      [[{ 'external_id' => '1010|300', 'name' => 'A', 'external_name' => 'B' }], 'clinic 1: external_id must be digits only'],
      [[{ 'external_id' => '1', 'name' => 'A', 'external_name' => "Henry Ford\u00A0Beck Rd" }], 'clinic 1: external_name has a tab']
    ].each do |input, message|
      context "with #{input.inspect}" do
        let(:entries) { input }

        it 'saves nothing and explains why' do
          expect { result }.not_to change(ClinicLocation, :count)
          expect(result).to be_failed
          expect(result.lines.join("\n")).to include(message)
        end
      end
    end
  end
end
