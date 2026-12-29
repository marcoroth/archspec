# frozen_string_literal: true

require 'herb'
require 'prism'
require_relative 'base'

module ArchSpec
  module Sources
    # Parses ERB templates with Herb, exposing a complete Prism program and
    # suppression comments at their original template positions. ERB sources
    # contribute syntax facts without being indexed by Rubydex.
    class Erb < Base
      attr_reader :comments, :prism

      def self.extensions
        %w[.erb]
      end

      private

      def parse_file
        source = File.read(path)
        document = Herb.parse(source, prism_program: true).value
        # Herb omits the program payload for a completely empty file.
        parsed = source.empty? ? Prism.parse('', filepath: path) : Herb::PrismNodes.load_result(source, document.prism_node)
        @prism = parsed.value
        collect_comments!(source, document, parsed)
        parsed
      end

      def collect_comments!(source, document, parsed)
        @comments = []
        collect_erb_comments(document, source.b)
        parsed.comments.each do |comment|
          location = comment.location
          @comments << Comment.new(location.slice, location.start_line, location.start_column)
        end
        @comments.sort_by! { |comment| [comment.line, comment.column] }
      end

      def collect_erb_comments(node, bytes)
        process_erb_comment(node.content, bytes) if node.is_a?(Herb::AST::ERBCommentNode)

        node.compact_child_nodes.each do |child|
          collect_erb_comments(child, bytes)
        end
      end

      def process_erb_comment(token, bytes)
        start = token.location.start
        column = byte_column(bytes, token.range.from)
        token.value.each_line.with_index do |text, index|
          @comments << Comment.new(text, start.line + index, index.zero? ? column : 0)
        end
      end

      def byte_column(bytes, offset)
        line_start = (bytes.rindex("\n", offset - 1) || -1) + 1
        offset - line_start
      end
    end
  end
end
