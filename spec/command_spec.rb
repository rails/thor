require "helper"

describe Thor::Command do
  def command(options = {}, usage = "can_has")
    options.each do |key, value|
      options[key] = Thor::Option.parse(key, value)
    end

    @command ||= Thor::Command.new(:can_has, "I can has cheezburger", "I can has cheezburger\nLots and lots of it", nil, usage, options)
  end

  describe "#formatted_usage" do
    it "includes namespace within usage" do
      object = Struct.new(:namespace, :arguments).new("foo", [])
      expect(command(bar: :required).formatted_usage(object)).to eq("foo:can_has --bar=BAR")
    end

    it "includes subcommand name within subcommand usage" do
      object = Struct.new(:namespace, :arguments).new("main:foo", [])
      expect(command(bar: :required).formatted_usage(object, false, true)).to eq("foo can_has --bar=BAR")
    end

    it "removes default from namespace" do
      object = Struct.new(:namespace, :arguments).new("default:foo", [])
      expect(command(bar: :required).formatted_usage(object)).to eq(":foo:can_has --bar=BAR")
    end

    it "injects arguments into usage" do
      options = {required: true, type: :string}
      object = Struct.new(:namespace, :arguments).new("foo", [Thor::Argument.new(:bar, options)])
      expect(command(foo: :required).formatted_usage(object)).to eq("foo:can_has BAR --foo=FOO")
    end

    it "allows multiple usages" do
      object = Struct.new(:namespace, :arguments).new("foo", [])
      expect(command({bar: :required}, ["can_has FOO", "can_has BAR"]).formatted_usage(object, false)).to eq("can_has FOO --bar=BAR\ncan_has BAR --bar=BAR")
    end
  end

  describe "#dynamic" do
    it "creates a dynamic command with the given name" do
      expect(Thor::DynamicCommand.new("command").name).to eq("command")
      expect(Thor::DynamicCommand.new("command").description).to eq("A dynamically-generated command")
      expect(Thor::DynamicCommand.new("command").usage).to eq("command")
      expect(Thor::DynamicCommand.new("command").options).to eq({})
    end

    it "does not invoke an existing method" do
      dub = double
      expect(dub.class).to receive(:handle_no_command_error).with("to_s")
      Thor::DynamicCommand.new("to_s").run(dub)
    end
  end

  describe "#dup" do
    it "dup options hash" do
      command = Thor::Command.new("can_has", nil, nil, nil, nil, foo: true, bar: :required)
      command.dup.options.delete(:foo)
      expect(command.options[:foo]).to be
    end

    it "dups the requirements list" do
      command = Thor::Command.new("can_has", nil, nil, nil, nil, {}, {}, [Thor::Requirement.new(:other)])
      command.dup.requirements.clear
      expect(command.requirements.size).to eq(1)
    end
  end

  describe "#requirements" do
    it "defaults to an empty list for the seven-argument form" do
      command = Thor::Command.new("can_has", nil, nil, nil, nil, {}, {})
      expect(command.requirements).to eq([])
      expect(command.ancestor_name).to be_nil
    end

    it "accepts a list as the trailing argument" do
      requirement = Thor::Requirement.new(:other)
      command = Thor::Command.new("can_has", nil, nil, nil, nil, {}, {}, [requirement])
      expect(command.requirements).to eq([requirement])
    end
  end

  describe "#run" do
    it "runs a command by calling a method in the given instance" do
      dub = double
      expect(dub).to receive(:can_has) { |*args| args }
      expect(command.run(dub, [1, 2, 3])).to eq([1, 2, 3])
    end

    it "raises an error if the method to be invoked is private" do
      klass = Class.new do
        def self.handle_no_command_error(name)
          name
        end

        def can_has
          "fail"
        end
        private :can_has
      end

      expect(command.run(klass.new)).to eq("can_has")
    end

    it "handles NoMethodError raised when method_missing calls super" do
      klass = Class.new do
        def self.handle_no_command_error(name)
          name
        end

        def initialize
          @state = :ready
        end

        def method_missing(meth, *args)
          super
        end

        def respond_to_missing?(meth, include_private = false)
          super
        end
      end

      expect(command.run(klass.new)).to eq("can_has")
    end

    it "handles NoMethodError from method_missing after a bare NameError on the same thread" do
      klass = Class.new do
        def self.handle_no_command_error(name)
          name
        end

        def method_missing(meth, *args)
          super
        end

        def respond_to_missing?(meth, include_private = false)
          super
        end
      end

      expect { undefined_local_variable_or_method }.to raise_error(NameError)
      expect(command.run(klass.new)).to eq("can_has")
    end

    it "re-raises NoMethodError from method_missing when debugging is enabled" do
      klass = Class.new do
        def self.debugging
          true
        end

        def self.handle_no_command_error(name)
          name
        end

        def method_missing(meth, *args)
          super
        end

        def respond_to_missing?(meth, include_private = false)
          super
        end
      end

      expect { command.run(klass.new) }.to raise_error(NoMethodError)
    end

    it "re-raises NoMethodError raised for another method inside method_missing" do
      klass = Class.new do
        def self.handle_no_command_error(name)
          name
        end

        def method_missing(meth, *args)
          if meth == :can_has
            self.other_missing_method
          else
            super
          end
        end

        def respond_to_missing?(meth, include_private = false)
          super
        end
      end

      expect { command.run(klass.new) }.to raise_error(NoMethodError)
    end

    it "re-raises NoMethodError raised on another receiver inside method_missing" do
      klass = Class.new do
        def self.handle_no_command_error(name)
          name
        end

        def method_missing(meth, *args)
          Object.new.public_send(meth, *args)
        end

        def respond_to_missing?(meth, include_private = false)
          super
        end
      end

      expect { command.run(klass.new) }.to raise_error(NoMethodError)
    end

    it "re-raises NoMethodError raised without a receiver inside method_missing" do
      klass = Class.new do
        def self.handle_no_command_error(name)
          name
        end

        def method_missing(meth, *_args)
          raise NoMethodError.new("custom error", meth)
        end

        def respond_to_missing?(meth, include_private = false)
          super
        end
      end

      expect { command.run(klass.new) }.to raise_error(NoMethodError, "custom error")
    end

    it "re-raises NoMethodError when a public command calls super with no superclass method" do
      klass = Class.new do
        def self.handle_no_command_error(name)
          name
        end

        def can_has
          super
        end
      end

      expect { command.run(klass.new) }.to raise_error(NoMethodError)
    end
  end
end
