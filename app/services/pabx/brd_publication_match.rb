# frozen_string_literal: true

module Pabx::BrdPublicationMatch
  private

  def matches_identity?(item, raw)
    case @resource
    when 'numbers' then item[:id] == @plan['external_id']
    when 'extensions' then item[:name] == @fields['ramal']
    when 'queues' then queue_number(raw) == @fields['qId']
    when 'ivr' then item[:name] == @fields['descricao']
    when 'audio' then same_audio?(item, raw)
    when 'hours' then item[:name] == @fields['nome']
    end
  end

  def same_audio?(item, raw)
    item[:name] == @fields['alias'] && raw['type'] == @plan['kind']
  end

  def same_number?(row, raw)
    !row[:unconfirmed] && row[:did] == @plan['number'] && matching_number?(row, raw)
  end

  def matches_fields?(row, raw)
    case @resource
    when 'numbers' then same_number?(row, raw)
    when 'extensions' then same_fields?(raw, ['ramal'])
    when 'queues' then same_queue?(raw)
    when 'hours' then row[:periods] == periods
    when 'ivr' then Pabx::BrdMenuGuard.new(@plan['external_id']).matches?(@fields, row, raw)
    when 'audio' then same_fields?(raw, ['alias'])
    end
  end

  def check_audio!(row, raw)
    changed! unless row[:kind] == @plan['kind']
    return unless row[:kind] == 'moh' && !@fields.key?('categoria_id') && !raw['categoria_id'].nil?

    category = raw['categoria_id'].to_s
    changed! unless category.match?(/\A[1-9]\d{0,14}\z/)
    @plan['retained'] = { 'categoria_id' => category.to_i }
  end

  def same_queue?(raw)
    raw['selectto'].is_a?(Array) && raw['selectto'].map(&:to_s) == @fields['selectto'].map(&:to_s) &&
      same_fields?(raw, %w[qId selectto])
  end

  def matching_number?(row, raw)
    return same_fields?(raw) unless raw.key?('forward_alias')

    code = @fields['did_destino']
    target = { 'R' => 'ramais', 'U' => 'uras', 'T' => 'times', 'P' => 'regras', 'Q' => 'filas', 'A' => 'audios' }.fetch(code)
    row[:route_code] == code && row[:route_ref] == @fields[target].to_s && same_fields?(raw, ['did_destino', target])
  end

  def same_fields?(raw, skip = [])
    @plan.fetch('retained', {}).merge(@fields).except(*skip).all? { |key, value| raw.key?(key) && raw[key].to_s == value.to_s }
  end

  def periods
    { '' => @fields['semana'].join(','), '_saturday' => @fields['sabado'], '_sunday' => @fields['domingo'] }.filter_map do |suffix, days|
      next if days.blank?

      start_time = @fields.fetch("hour_ini#{suffix}")
      end_time = @fields.fetch("hour_fin#{suffix}")
      { days: days, start: "#{start_time}:00", end: "#{end_time}:00" }
    end
  end
end
