# frozen_string_literal: true

require 'csv'
require 'zip'

class JrcServiceDesk::AssetWorkbook
  MAX_UPLOAD = 20.megabytes
  MAX_EXPANDED = 320.megabytes
  MAX_WORKSHEET = 100.megabytes
  MAX_ROWS = 2000
  MAX_COLUMNS = 150
  NS = { 'x' => 'http://schemas.openxmlformats.org/spreadsheetml/2006/main',
         'r' => 'http://schemas.openxmlformats.org/officeDocument/2006/relationships' }.freeze
  EXCLUDED = /\b(?:plaud|maquinas? de cartao|conserto jna|pilhas?|pilhar)\b/
  SENSITIVE = /\b(?:senha|password|passcode|segredo|credenciais?|credentials?|pin|token)\b/
  HEADERS = { 'carregador de celular' => 2 }.freeze
  CATEGORY_PATTERNS = {
    /\b(?:notebook|laptop)s?\b/ => 'Notebooks', /\b(?:celular|iphone|smartphone|aparelho)s?\b/ => 'Celulares',
    /\b(?:cpu|computador|desktop)s?\b/ => 'Computadores e CPUs', /\bmonitore?s?\b/ => 'Monitores',
    /\b(?:ipad|tablet)s?\b/ => 'Tablets e iPads', /\bheadsets?\b/ => 'Headsets',
    /\bteclados?\b/ => 'Teclados', /\b(?:mouse|mouses)\b/ => 'Mouses', /\bweb\s*ca[mn]s?\b/ => 'Webcams',
    /\bcarregadores? de celular\b/ => 'Carregadores de celular'
  }.freeze
  EMPTY_ROWS = %r{<row\b[^<>]*/>|<row\b[^<>]*>(?:\s*<c\b[^<>]*/>)*\s*</row>}

  class Worksheet < Nokogiri::XML::SAX::Document
    def initialize(strings, output)
      super()
      @strings = strings
      @output = output
    end

    def start_element_namespace(name, attributes = [], *_namespace)
      case name
      when 'row'
        @number = attribute(attributes, 'r').to_i
        @values = {}
      when 'c'
        @key = attribute(attributes, 'r').to_s[/\A[A-Z]{1,3}(?=\d)/]
        @type = attribute(attributes, 't')
        @text = nil
        @formula = false
      when 'f' then @formula = true
      when 'v', 't'
        @capture = @key && @values.size < MAX_COLUMNS
        @text ||= +'' if @capture
      end
    end

    def characters(text)
      @text << text if @capture
    end

    def end_element_namespace(name, *_namespace)
      case name
      when 'v', 't' then @capture = false
      when 'c'
        if @key && @text && !@formula
          value = @type == 's' ? @strings[Integer(@text, 10)] : @text
          @values[@key] = value if value.present?
        end
        @key = nil
      when 'row'
        @output << [@number, @values] if @values.present?
      end
    end

    def error(_message)
      raise ArgumentError, 'Invalid worksheet XML'
    end

    private

    def attribute(attributes, name)
      attributes.find { |entry| entry.localname == name }&.value
    end
  end

  attr_reader :sheets, :excluded, :filename

  def initialize(upload)
    raise ArgumentError, 'Invalid spreadsheet upload' unless upload.respond_to?(:tempfile) && upload.size.between?(1, MAX_UPLOAD)

    @sheets = {}
    @excluded = []
    @filename = File.basename(upload.original_filename.to_s)
    @initial_inventory = self.class.jrc_inventory_filename?(@filename)
    @row_count = 0
    case File.extname(@filename).downcase
    when '.xlsx' then read_xlsx(upload.tempfile.path)
    when '.csv' then read_csv(upload.tempfile.path)
    else raise ArgumentError, 'Use XLSX or CSV'
    end
  rescue Zip::Error, Nokogiri::XML::SyntaxError, CSV::MalformedCSVError, EncodingError
    raise ArgumentError, 'Invalid spreadsheet contents'
  end

  def jrc_inventory?
    @initial_inventory && File.extname(filename).casecmp?('.xlsx')
  end

  def self.jrc_inventory_filename?(filename)
    File.basename(filename, File.extname(filename)).sub(/\s*\(\d+\)\z/, '').then do |name|
      normalize(name) == 'controle dos equipamentos jrc atualizado'
    end
  end

  def self.normalize(value)
    I18n.transliterate(value.to_s).downcase.gsub(/[^a-z0-9]+/, ' ').squish
  end

  def inventory_groups
    return sheets.transform_values { |sheet| sheet.merge(source: 'CSV') } if File.extname(filename).casecmp?('.csv')
    return sheets.to_h { |name, sheet| [name, sheet.merge(source: name)] } unless @initial_inventory

    sheets.each_with_object({}) do |(name, sheet), groups|
      case self.class.normalize(name)
      when 'teclado mouse'
        { 'Mouses' => %w[E F], 'Teclados' => %w[G H], 'Webcams' => %w[I J] }.each do |category, (description, value)|
          next unless sheet[:headers].key?(description)

          columns = %w[A B C D] + [description, value]
          rows = sheet[:rows].select { |row| row[:values][description].present? }
          next if rows.empty?

          add_group(groups, name, category, sheet[:headers].slice(*columns), rows, name_column: description)
        end
      when 'monitores ipad', 'estoque', 'notebook monitor cel inativo'
        kind = self.class.normalize(name)
        column = { 'estoque' => 'F', 'notebook monitor cel inativo' => 'C' }.fetch(kind, 'G')
        sheet[:rows].group_by do |row|
          inferred_category(kind, row[:values][column])
        end.each do |category, rows|
          next if category == :excluded

          add_group(groups, name, category, sheet[:headers], rows, name_column: kind == 'monitores ipad' ? 'G' : nil)
        end
      else
        groups[name] = sheet.merge(source: name)
      end
    end
  end

  private

  def inferred_category(kind, value)
    text = self.class.normalize(value)
    return :excluded if text.match?(EXCLUDED)
    return 'Tablets e iPads' if kind == 'monitores ipad' && text.match?(/\b(?:ipad|tablet)s?\b/)
    return 'Monitores' if kind == 'monitores ipad' && text.match?(/\bmonitor(?:es)?\b/)

    CATEGORY_PATTERNS.find { |pattern, _category| text.match?(pattern) }&.last
  end

  def add_group(groups, name, category, headers, rows, name_column:)
    key = "#{name} · #{category || 'Revisar'}"
    groups[key] = { source: name, category: category, headers: headers, rows: rows, name_column: name_column }
  end

  def read_csv(path)
    rows = CSV.foreach(path, encoding: 'bom|utf-8').each_with_index.lazy.map do |values, index|
      [index + 1, values.take(MAX_COLUMNS).map.with_index { |value, column| [column.to_s, value] }.to_h]
    end
    store_sheet('CSV', rows, header_number: 1)
  end

  def read_xlsx(path)
    Zip::File.open(path) do |archive|
      raise ArgumentError, 'Spreadsheet is too large' unless archive.entries.sum(&:size) <= MAX_EXPANDED

      workbook = document(archive, 'xl/workbook.xml')
      relationships = document(archive, 'xl/_rels/workbook.xml.rels')
      targets = relationships.xpath('//*[local-name()="Relationship"]').to_h { |node| [node['Id'], node['Target']] }
      strings = archive.find_entry('xl/sharedStrings.xml') ? document(archive, 'xl/sharedStrings.xml').xpath('//x:si', NS).map(&:text) : []
      workbook.xpath('//x:sheet', NS).each do |node|
        name = node['name'].to_s.strip
        normalized = self.class.normalize(name)
        next if normalized == 'orientacoes'
        if @initial_inventory && normalized.match?(EXCLUDED)
          @excluded << name
          next
        end
        target = targets[node.attribute_with_ns('id', NS.fetch('r'))&.value].to_s
        target = target.start_with?('/') ? target.delete_prefix('/') : "xl/#{target}"
        raise ArgumentError, 'Invalid worksheet path' unless target.match?(%r{\Axl/worksheets/[\w.-]+\.xml\z})

        entry = archive.find_entry(target)
        raise ArgumentError, 'Missing or oversized worksheet' unless entry && entry.size <= MAX_WORKSHEET

        entry.get_input_stream do |stream|
          header_number = @initial_inventory ? HEADERS.fetch(normalized, 1) : 1
          store_sheet(name, worksheet_rows(stream, strings), header_number: header_number)
        end
      end
    end
  end

  def document(archive, name)
    entry = archive.find_entry(name)
    raise ArgumentError, 'Invalid workbook metadata' unless entry && entry.size <= 10.megabytes

    xml = entry.get_input_stream(&:read)
    raise ArgumentError, 'Unsupported XML declarations' if xml.include?('<!DOCTYPE') || xml.include?('<!ENTITY')

    Nokogiri::XML(xml) { |options| options.strict.nonet }
  end

  def worksheet_rows(stream, strings)
    Enumerator.new do |output|
      # Excel may store a styled empty row for virtually the entire sheet. Drop
      # only the exact empty-row representation before sending XML to the parser.
      xml = stream.read(MAX_WORKSHEET + 1)
      raise ArgumentError, 'Worksheet is too large' if xml.bytesize > MAX_WORKSHEET
      raise ArgumentError, 'Unsupported XML declarations' if xml.include?('<!DOCTYPE') || xml.include?('<!ENTITY')

      xml.gsub!(EMPTY_ROWS, '')
      Nokogiri::XML::SAX::Parser.new(Worksheet.new(strings, output)).parse_memory(xml)
    end
  end

  def store_sheet(name, rows, header_number:)
    headers = {}
    data = []
    rows.each do |number, values|
      next if number < header_number
      next if values.values.none?(&:present?)

      if number == header_number
        headers = values.select do |_column, title|
          title.is_a?(String) && title.strip.present? && title.size <= 100 && !self.class.normalize(title).match?(SENSITIVE)
        end
        next
      end

      kept = values.slice(*headers.keys).compact
      next if kept.values.none?(&:present?)

      @row_count += 1
      raise ArgumentError, 'Spreadsheet exceeds the row limit' if @row_count > MAX_ROWS

      data << { number: number, values: kept }
    end
    @sheets[name] = { headers: headers, rows: data } if headers.present?
  end
end
