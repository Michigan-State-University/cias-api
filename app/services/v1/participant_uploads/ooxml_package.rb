# frozen_string_literal: true

class V1::ParticipantUploads::OoxmlPackage
  Unreadable = Class.new(StandardError)
  Entry = Struct.new(:name, :compression, :packed_size, :offset)

  END_SIGNATURE = "PK\x05\x06".b
  ZIP64_LOCATOR_SIGNATURE = "PK\x06\x07".b
  ENTRY_SIGNATURE = "PK\x01\x02".b
  LOCAL_SIGNATURE = "PK\x03\x04".b
  END_BYTES = 22
  ZIP64_LOCATOR_BYTES = 20
  ENTRY_BYTES = 46
  LOCAL_BYTES = 30
  COMMENT_MAX_BYTES = 65_535
  DIRECTORY_MAX_BYTES = 4.megabytes
  CONTENT_TYPES_MAX_BYTES = 1.megabyte
  INFLATE_CHUNK_BYTES = 16.kilobytes
  ZIP64_COUNT = 0xFFFF
  ZIP64_FIELD = 0xFFFFFFFF
  STORED = 0
  DEFLATED = 8
  CONTENT_TYPES_PART = '[content_types].xml'
  MACRO_PART = /vbaproject|vbadata|macrosheets/
  MACRO_CONTENT_TYPE = /vba|macro/

  def initialize(io)
    @io = io
  end

  def macros?
    entries.any? { |entry| entry.name.match?(MACRO_PART) } ||
      content_types.any? { |content_type| content_type.match?(MACRO_CONTENT_TYPE) }
  end

  private

  def entries
    @entries ||= begin
      offset, size, count = directory_location
      bytes = read_at(offset, size)
      position = 0
      Array.new(count) do
        entry, position = entry_at(bytes, position)
        entry
      end
    end
  end

  def entry_at(bytes, position)
    header = bytes.byteslice(position, ENTRY_BYTES).to_s
    raise Unreadable unless header.bytesize == ENTRY_BYTES && header.start_with?(ENTRY_SIGNATURE)

    compression, = header.unpack('@10v')
    packed_size, = header.unpack('@20V')
    name_length, extra_length, comment_length = header.unpack('@28v3')
    offset, = header.unpack('@42V')
    name = bytes.byteslice(position + ENTRY_BYTES, name_length).to_s
    raise Unreadable unless name.bytesize == name_length

    [Entry.new(name.downcase, compression, packed_size, offset),
     position + ENTRY_BYTES + name_length + extra_length + comment_length]
  end

  def directory_location
    tail_start = [@io.size - END_BYTES - COMMENT_MAX_BYTES - ZIP64_LOCATOR_BYTES, 0].max
    tail = read_at(tail_start, @io.size - tail_start)
    positions = end_record_positions(tail)
    raise Unreadable unless positions.one?

    position = positions.first
    raise Unreadable if tail.byteslice([position - ZIP64_LOCATOR_BYTES, 0].max, 4) == ZIP64_LOCATOR_SIGNATURE

    validated_location(tail.byteslice(position, END_BYTES), tail_start + position)
  end

  def end_record_positions(tail)
    positions = []
    position = -1
    positions << position while (position = tail.index(END_SIGNATURE, position + 1))
    positions.select do |candidate|
      record = tail.byteslice(candidate, END_BYTES)
      record.bytesize == END_BYTES && candidate + END_BYTES + record.unpack1('@20v') == tail.bytesize
    end
  end

  def validated_location(record, record_offset)
    disk, directory_disk, disk_count, count, size, offset = record.unpack('@4v4V2')
    raise Unreadable unless disk.zero? && directory_disk.zero? && disk_count == count
    raise Unreadable if count == ZIP64_COUNT || size == ZIP64_FIELD || offset == ZIP64_FIELD
    raise Unreadable if size > DIRECTORY_MAX_BYTES || offset + size > record_offset

    [offset, size, count]
  end

  def content_types
    parts = entries.select { |entry| entry.name == CONTENT_TYPES_PART }
    raise Unreadable unless parts.one?

    document = Nokogiri::XML(unpack(parts.first)) { |config| config.strict.nonet }
    raise Unreadable if document.root.nil? || document.internal_subset

    document.xpath("//@*[local-name()='ContentType']").map { |attribute| attribute.value.downcase }
  rescue Nokogiri::XML::SyntaxError
    raise Unreadable
  end

  def unpack(entry)
    raise Unreadable if entry.packed_size > CONTENT_TYPES_MAX_BYTES

    local = read_at(entry.offset, LOCAL_BYTES)
    raise Unreadable unless local.start_with?(LOCAL_SIGNATURE)

    packed = read_at(entry.offset + LOCAL_BYTES + local.unpack('@26v2').sum, entry.packed_size)
    case entry.compression
    when STORED then packed
    when DEFLATED then inflate(packed)
    else raise Unreadable
    end
  end

  def inflate(packed)
    inflater = Zlib::Inflate.new(-Zlib::MAX_WBITS)
    unpacked = +''.b
    0.step(packed.bytesize - 1, INFLATE_CHUNK_BYTES) do |start|
      inflater.inflate(packed.byteslice(start, INFLATE_CHUNK_BYTES)) do |chunk|
        unpacked << chunk
        raise Unreadable if unpacked.bytesize > CONTENT_TYPES_MAX_BYTES
      end
    end
    unpacked
  rescue Zlib::Error
    raise Unreadable
  ensure
    inflater&.close
  end

  def read_at(offset, length)
    raise Unreadable if offset.negative? || length.negative? || offset + length > @io.size
    return +''.b if length.zero?

    @io.seek(offset)
    bytes = @io.read(length).to_s.b
    raise Unreadable unless bytes.bytesize == length

    bytes
  end
end
