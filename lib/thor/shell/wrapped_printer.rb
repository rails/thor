require_relative "column_printer"
require_relative "terminal"

class Thor
  module Shell
    class WrappedPrinter < ColumnPrinter
      def print(message)
        width = Terminal.terminal_width - @indent
        paras = message.split("\n\n")

        paras.map! do |unwrapped|
          unwrapped.split("\005", -1).map { |line| wrap_line(line, width) }.join("\n")
        end

        paras.each do |para|
          para.split("\n").each do |line|
            stdout.puts line.insert(0, " " * @indent)
          end
          stdout.puts unless para == paras.last
        end
      end

    private

      def wrap_line(line, width)
        words = line.split(" ")
        counter = words.first.to_s.length
        words.inject do |memo, word|
          if (counter + word.length + 1) < width
            counter += word.length + 1
            "#{memo} #{word}"
          else
            counter = word.length
            "#{memo}\n#{word}"
          end
        end
      end
    end
  end
end

