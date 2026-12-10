# frozen_string_literal: true

# Speech is an explicit Account-provider capability, never a chat compatibility guess.
module JrcAi::SpeechSynthesis
  class Error < StandardError
    attr_reader :code

    def initialize(code)
      @code = code
      super(code.to_s)
    end
  end
end
