# typed: true
# frozen_string_literal: true

require "test_helper"

module RBI
  class MergeTest < Minitest::Test
    include TestHelper

    def test_merge_empty_trees
      tree1 = Tree.new
      tree2 = Tree.new
      res = tree1.merge(tree2)
      assert_equal("", res.string)
    end

    def test_merge_empty_tree_into_tree
      tree1 = parse_rbi(<<~RBI)
        class Foo; end
      RBI

      tree2 = Tree.new

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class Foo; end
      RBI
    end

    def test_merge_tree_into_empty_tree
      tree1 = Tree.new

      tree2 = parse_rbi(<<~RBI)
        class Foo; end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class Foo; end
      RBI
    end

    def test_merge_scopes_together
      tree1 = parse_rbi(<<~RBI)
        class A; end
        class B; end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class C; end
        class D; end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A; end
        class B; end
        class C; end
        class D; end
      RBI
    end

    def test_merge_nested_scopes_together
      tree1 = parse_rbi(<<~RBI)
        class A
          class B; end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class C
          class D; end
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A
          class B; end
        end

        class C
          class D; end
        end
      RBI
    end

    def test_merge_same_scopes_together
      tree1 = parse_rbi(<<~RBI)
        class A
          class B; end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class A
          class B; end
          class C; end
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A
          class B; end
          class C; end
        end
      RBI
    end

    def test_merge_constants_together
      tree1 = parse_rbi(<<~RBI)
        class A
          A = 42
        end
        B = 42
      RBI

      tree2 = parse_rbi(<<~RBI)
        class A
          A = 42
          B = 42
        end
        B = 42
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A
          A = 42
          B = 42
        end

        B = 42
      RBI
    end

    def test_merge_attributes_together
      tree1 = parse_rbi(<<~RBI)
        class A
          attr_reader :a
          attr_writer :a
          attr_accessor :b
          attr_reader :c, :d
          attr_writer :e
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class A
          attr_reader :a
          attr_writer :a
          attr_accessor :b
          attr_reader :c, :d
          attr_writer :f
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A
          attr_reader :a
          attr_writer :a
          attr_accessor :b
          attr_reader :c, :d
          attr_writer :e
          attr_writer :f
        end
      RBI
    end

    def test_merge_methods_together
      tree1 = parse_rbi(<<~RBI)
        class A
          def a; end
          def b; end
          def c(a, b:, &d); end
          def d(a); end
          def x(a = T.unsafe(nil), b: T.unsafe(nil)); end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class A
          def a; end
          def b; end
          def c(a, b:, &d); end
          def e(a); end
          def x(a = false, b: "foo"); end
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A
          def a; end
          def b; end
          def c(a, b:, &d); end
          def d(a); end
          def x(a = T.unsafe(nil), b: T.unsafe(nil)); end
          def e(a); end
        end
      RBI
    end

    def test_merge_mixins_together
      tree1 = parse_rbi(<<~RBI)
        class A
          include A
          extend B
          mixes_in_class_methods C
          include D, E, F
          include G
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class A
          include A
          extend B
          mixes_in_class_methods C
          include D, E, F
          include H
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A
          include A
          extend B
          mixes_in_class_methods C
          include D, E, F
          include G
          include H
        end
      RBI
    end

    def test_merge_helpers_together
      tree1 = parse_rbi(<<~RBI)
        class A
          abstract!
          interface!
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class A
          interface!
          sealed!
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A
          abstract!
          interface!
          sealed!
        end
      RBI
    end

    def test_merge_sends_together
      tree1 = parse_rbi(<<~RBI)
        class A
          foo :bar, :baz
          bar
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class A
          foo :bar, :baz
          baz
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A
          foo :bar, :baz
          bar
          baz
        end
      RBI
    end

    def test_merge_type_members_together
      tree1 = parse_rbi(<<~RBI)
        class A
          Foo = type_member {{ fixed: Integer }}
          Bar = type_template {{ upper: String }}
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class A
          Foo = type_member {
            { fixed: Integer }
          }
          Bar = type_template {
            { upper: String }
          }
          Baz = type_template
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A
          Foo = type_member {{ fixed: Integer }}
          Bar = type_template {{ upper: String }}
          Baz = type_template
        end
      RBI

      res = tree2.merge(tree1)
      assert_equal(<<~RBI, res.string)
        class A
          Foo = type_member {
            { fixed: Integer }
          }
          Bar = type_template {
            { upper: String }
          }
          Baz = type_template
        end
      RBI
    end

    def test_merge_structs_together
      tree1 = parse_rbi(<<~RBI)
        class A < T::Struct
          prop :a, Integer
          const :b, Integer
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class A < T::Struct
          const :b, Integer
          prop :c, Integer
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A < T::Struct
          prop :a, Integer
          const :b, Integer
          prop :c, Integer
        end
      RBI
    end

    def test_merge_enums_together
      tree1 = parse_rbi(<<~RBI)
        class A < T::Enum
          enums do
            A = new
            B = new
          end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class A < T::Enum
          enums do
            B = new
            C = new
          end
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A < T::Enum
          enums do
            A = new
            B = new
            C = new
          end
        end
      RBI
    end

    def test_merge_signatures
      tree1 = parse_rbi(<<~RBI)
        class A
          def m1; end

          sig { void }
          def m2; end

          sig { returns(Integer) }
          def m3; end

          attr_reader :a1

          sig { void }
          attr_writer :a2

          sig { returns(Integer) }
          attr_accessor :a3
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class A
          sig { returns(Integer) }
          def m1; end

          def m2; end

          sig { returns(Integer) }
          def m3; end

          sig { returns(Integer) }
          attr_reader :a1

          attr_writer :a2

          sig { returns(Integer) }
          attr_accessor :a3
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A
          sig { returns(Integer) }
          def m1; end

          sig { void }
          def m2; end

          sig { returns(Integer) }
          def m3; end

          sig { returns(Integer) }
          attr_reader :a1

          sig { void }
          attr_writer :a2

          sig { returns(Integer) }
          attr_accessor :a3
        end
      RBI
    end

    def test_merge_comments
      tree1 = parse_rbi(<<~RBI)
        # Comment A1
        class A
          # Comment a1
          attr_reader :a
          # Comment m1
          def m; end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        # Comment A1
        # Comment A2
        # Comment A3
        class A
          # Comment a2
          attr_reader :a
          # Comment m1
          # Comment m2
          def m; end
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        # Comment A1
        # Comment A2
        # Comment A3
        class A
          # Comment a1
          # Comment a2
          attr_reader :a

          # Comment m1
          # Comment m2
          def m; end
        end
      RBI
    end

    def test_merge_tree_comments_together
      tree1 = parse_rbi(<<~RBI)
        # typed: true

        # Some comments
      RBI

      tree2 = parse_rbi(<<~RBI)
        # typed: true

        # Other comments
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        # typed: true

        # Some comments
        # Other comments
      RBI
    end

    def test_merge_tree_comments_deduplicates_repeated_new_comments
      tree1 = Tree.new
      tree2 = Tree.new
      tree2.comments << Comment.new("New comment")
      tree2.comments << Comment.new("New comment")

      res = tree1.merge(tree2)

      assert_equal(["New comment"], res.comments.map(&:text))
    end

    def test_merge_many_distinct_comments_does_not_compare_every_pair
      count = 2_000
      texts = (1..count).map { |i| "Comment #{i}" }

      tree1 = parse_rbi(texts.map { |text| "# #{text}" }.join("\n") + "\n\nclass A; end\n")
      tree2 = parse_rbi((texts + ["Comment extra"]).map { |text| "# #{text}" }.join("\n") + "\n\nclass B; end\n")

      equality_checks = 0
      (tree1.comments + tree2.comments).each do |comment|
        comment.define_singleton_method(:==) do |other|
          equality_checks += 1
          super(other)
        end
      end

      res = tree1.merge(tree2)

      assert_equal(texts + ["Comment extra"], res.comments.map(&:text))

      # Each merged comment must only be compared against the existing comments sharing its text,
      # not against the whole list, otherwise merging is quadratic in the number of comments
      assert_operator(equality_checks, :<, 3 * count)
    end

    def test_merge_create_conflict_tree_for_scopes
      tree1 = parse_rbi(<<~RBI)
        class Foo
          A = 10
        end

        module Bar
          B = 10

          class Baz < Foo
            C = 10
          end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        module Foo
          A = 10
        end

        class Bar
          B = 10

          class Baz < Bar
            C = 10
          end
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        <<<<<<< left
        class Foo
        =======
        module Foo
        >>>>>>> right
          A = 10
        end

        <<<<<<< left
        module Bar
        =======
        class Bar
        >>>>>>> right
          B = 10

          <<<<<<< left
          class Baz < Foo
          =======
          class Baz < Bar
          >>>>>>> right
            C = 10
          end
        end
      RBI
    end

    def test_merge_create_conflict_tree_for_structs
      tree1 = parse_rbi(<<~RBI)
        A = Struct.new(:a) do
          def m; end
        end

        B = Struct.new(:b)

        C = Struct.new(:b, keyword_init: true) do
          def m; end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        A = Struct.new(:a) do
          def m1; end
        end

        B = Struct.new(:x) do
          def m; end
        end

        C = Struct.new(:b) do
          def m; end
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        A = ::Struct.new(:a) do
          def m; end
          def m1; end
        end

        <<<<<<< left
        B = ::Struct.new(:b) do
        =======
        B = ::Struct.new(:x) do
        >>>>>>> right
          def m; end
        end

        <<<<<<< left
        C = ::Struct.new(:b, keyword_init: true) do
        =======
        C = ::Struct.new(:b) do
        >>>>>>> right
          def m; end
        end
      RBI
    end

    def test_merge_create_conflict_tree_for_constants
      tree1 = parse_rbi(<<~RBI)
        class Foo
          A = 10
        end
        B = 10
      RBI

      tree2 = parse_rbi(<<~RBI)
        class Foo
          A = 42
        end
        B = 42
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class Foo
          <<<<<<< left
          A = 10
          =======
          A = 42
          >>>>>>> right
        end
        <<<<<<< left
        B = 10
        =======
        B = 42
        >>>>>>> right
      RBI
    end

    def test_merge_create_conflict_tree_constants_and_scopes
      tree1 = parse_rbi(<<~RBI)
        class A; end
        module B; end
        module C; end
        class D < A; end
        module E
          module F; end
        end
        G = C
      RBI

      tree2 = parse_rbi(<<~RBI)
        module A; end
        class B; end
        C = 42
        class D; end
        module E::F; end
        class G < B; end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        <<<<<<< left
        class A; end
        =======
        module A; end
        >>>>>>> right
        <<<<<<< left
        module B; end
        =======
        class B; end
        >>>>>>> right
        <<<<<<< left
        module C; end
        =======
        C = 42
        >>>>>>> right
        <<<<<<< left
        class D < A; end
        =======
        class D; end
        >>>>>>> right

        module E
          module F; end
        end
        <<<<<<< left
        G = C
        =======
        class G < B; end
        >>>>>>> right
      RBI
    end

    def test_merge_create_conflict_tree_for_attributes
      tree1 = parse_rbi(<<~RBI)
        class Foo
          attr_accessor :a
          attr_accessor :b
          attr_accessor :c, :d
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class Foo
          attr_reader :a
          attr_writer :b
          attr_accessor :c
          attr_accessor :d
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class Foo
          <<<<<<< left
          attr_accessor :a
          attr_accessor :b
          attr_accessor :c, :d
          =======
          attr_reader :a
          attr_writer :b
          attr_accessor :c
          attr_accessor :d
          >>>>>>> right
        end
      RBI
    end

    def test_merge_create_conflict_tree_for_methods
      tree1 = parse_rbi(<<~RBI)
        class Foo
          def m1; end
          def m2(a); end
          def m3(a); end
          def m4(a, b, c); end
          def m5(a = 10); end
          def m6(a); end
          def m7(&a); end
          def m8(a: nil); end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class Foo
          def m1(a); end
          def m2; end
          def m3(b); end
          def m4(c, b, a); end
          def m5(a); end
          def m6(a:); end
          def m7(a); end
          def m8(a: 10); end
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class Foo
          <<<<<<< left
          def m1; end
          def m2(a); end
          def m3(a); end
          def m4(a, b, c); end
          def m5(a = 10); end
          def m6(a); end
          def m7(&a); end
          =======
          def m1(a); end
          def m2; end
          def m3(b); end
          def m4(c, b, a); end
          def m5(a); end
          def m6(a:); end
          def m7(a); end
          >>>>>>> right
          def m8(a: nil); end
        end
      RBI

      res = tree2.merge(tree1)
      assert_equal(<<~RBI, res.string)
        class Foo
          <<<<<<< left
          def m1(a); end
          def m2; end
          def m3(b); end
          def m4(c, b, a); end
          def m5(a); end
          def m6(a:); end
          def m7(a); end
          =======
          def m1; end
          def m2(a); end
          def m3(a); end
          def m4(a, b, c); end
          def m5(a = 10); end
          def m6(a); end
          def m7(&a); end
          >>>>>>> right
          def m8(a: 10); end
        end
      RBI
    end

    def test_merge_create_conflict_tree_for_mixins
      tree1 = parse_rbi(<<~RBI)
        class A
          include A, B
          extend A, B
          mixes_in_class_methods A, B
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class A
          include B
          extend B
          mixes_in_class_methods B
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A
          <<<<<<< left
          include A, B
          extend A, B
          mixes_in_class_methods A, B
          =======
          include B
          extend B
          mixes_in_class_methods B
          >>>>>>> right
        end
      RBI
    end

    def test_merge_create_conflict_tree_for_sends
      tree1 = parse_rbi(<<~RBI)
        class A
          foo A
          bar :bar
          baz
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class A
          foo B
          bar "bar"
          baz x
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A
          <<<<<<< left
          foo A
          bar :bar
          baz
          =======
          foo B
          bar "bar"
          baz x
          >>>>>>> right
        end
      RBI
    end

    def test_merge_create_conflict_tree_for_tstructs
      tree1 = parse_rbi(<<~RBI)
        class A < T::Struct
          prop :a, Integer
          const :b, Integer
          prop :c, Integer
          const :d, Integer, default: 10
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class A < T::Struct
          const :a, Integer
          prop :b, Integer
          prop :c, String
          const :d, Integer, default: 42
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class A < T::Struct
          <<<<<<< left
          prop :a, Integer
          const :b, Integer
          prop :c, Integer
          const :d, Integer, default: 10
          =======
          const :a, Integer
          prop :b, Integer
          prop :c, String
          const :d, Integer, default: 42
          >>>>>>> right
        end
      RBI
    end

    def test_merge_create_conflict_tree_for_signatures
      tree1 = parse_rbi(<<~RBI)
        class Foo
          sig { returns(Integer) }
          attr_reader :a

          sig { returns(Integer) }
          def m1; end

          sig { params(a: Integer).returns(Integer) }
          def m2(a); end

          sig { returns(Integer) }
          def m3; end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class Foo
          sig { returns(String) }
          attr_reader :a

          sig { void }
          def m1; end

          sig { params(a: String).returns(Integer) }
          def m2(a); end

          sig { abstract.returns(Integer) }
          def m3; end
        end
      RBI

      res = tree1.merge(tree2)
      assert_equal(<<~RBI, res.string)
        class Foo
          <<<<<<< left
          sig { returns(Integer) }
          attr_reader :a

          sig { returns(Integer) }
          def m1; end

          sig { params(a: Integer).returns(Integer) }
          def m2(a); end

          sig { returns(Integer) }
          def m3; end
          =======
          sig { returns(String) }
          attr_reader :a

          sig { void }
          def m1; end

          sig { params(a: String).returns(Integer) }
          def m2(a); end

          sig { abstract.returns(Integer) }
          def m3; end
          >>>>>>> right
        end
      RBI
    end

    def test_merge_return_the_list_of_conflicts
      tree1 = parse_rbi(<<~RBI)
        class Foo
          A = 10
        end
        B = 10
      RBI

      tree2 = parse_rbi(<<~RBI)
        module Foo
          A = 42
        end
        B = 42
      RBI

      merged_tree = tree1.merge(tree2)

      assert_equal(<<~STR.strip, merged_tree.conflicts.join("\n"))
        Conflicting definitions for `::Foo`
        Conflicting definitions for `::Foo::A`
        Conflicting definitions for `::B`
      STR
    end

    def test_merge_keep_left
      tree1 = parse_rbi(<<~RBI)
        module Foo
          A = 10

          class Bar
            def m1; end

            sig { void }
            def m2; end

            def m3; end
          end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        module Foo
          A = 42

          module Bar
            def m1(x); end

            sig { returns(Integer) }
            def m2; end

            def m4; end
          end
        end
      RBI

      res = tree1.merge(tree2, keep: Rewriters::Merge::Keep::LEFT)

      assert_equal(<<~RBI, res.string)
        module Foo
          A = 10

          class Bar
            def m1; end

            sig { void }
            def m2; end

            def m3; end
            def m4; end
          end
        end
      RBI
    end

    def test_merge_keep_right
      tree1 = parse_rbi(<<~RBI)
        module Foo
          A = 10

          class Bar
            def m1; end

            sig { void }
            def m2; end

            def m3; end
          end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        module Foo
          A = 42

          module Bar
            def m1(x); end

            sig { returns(Integer) }
            def m2; end

            def m4; end
          end
        end
      RBI

      res = tree1.merge(tree2, keep: Rewriters::Merge::Keep::RIGHT)

      assert_equal(<<~RBI, res.string)
        module Foo
          A = 42

          module Bar
            def m1(x); end

            sig { returns(Integer) }
            def m2; end

            def m3; end
            def m4; end
          end
        end
      RBI
    end

    def test_merge_trees_with_singleton_classes
      tree1 = parse_rbi(<<~RBI)
        module Foo
          class << self
            def m1; end

            sig { void }
            def m2; end
          end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        module Foo
          def self.m1(x); end

          sig { returns(Integer) }
          def self.m2; end
        end
      RBI

      res = tree1.merge(tree2, keep: Rewriters::Merge::Keep::RIGHT)

      assert_equal(<<~RBI, res.string)
        module Foo
          class << self
            def m1(x); end

            sig { returns(Integer) }
            def m2; end
          end
        end
      RBI
    end

    def test_merge_trees_with_singleton_classes_with_scope
      tree1 = parse_rbi(<<~RBI)
        module Foo
          def self.m1(x); end

          sig { returns(Integer) }
          def self.m2; end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        module Foo
          class << self
            def m1; end

            sig { void }
            def m2; end
          end
        end
      RBI

      res = tree1.merge(tree2, keep: Rewriters::Merge::Keep::RIGHT)

      assert_equal(<<~RBI, res.string)
        module Foo
          class << self
            def m1; end

            sig { void }
            def m2; end
          end
        end
      RBI
    end

    # When methods are structurally identical (same param types, count, and order) but differ only
    # in parameter names, they should be treated as compatible when at most one side has all
    # anonymous params (names being `nil`). In that case, we use the non-anonymous names.

    def test_merge_methods_with_anonymous_params
      tree1 = parse_rbi(<<~RBI)
        class Foo
          def m1(*a); end
          def m2(*); end
          def m3(*a, **b); end
          def m4(a, b = nil, *, d:, e: nil, **, &); end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class Foo
          def m1(*); end
          def m2(*a); end
          def m3(*, **); end
          def m4(a, b = nil, *c, d:, e: nil, **f, &g); end
        end
      RBI

      # Non-anonymous names are always preferred, regardless of which side they come from.
      # The keep argument has no effect since the methods are compatible.
      [Rewriters::Merge::Keep::NONE, Rewriters::Merge::Keep::LEFT, Rewriters::Merge::Keep::RIGHT].each do |keep|
        res = tree1.merge(tree2, keep: keep)

        assert_equal(<<~RBI, res.string)
          class Foo
            def m1(*a); end
            def m2(*a); end
            def m3(*a, **b); end
            def m4(a, b = nil, *c, d:, e: nil, **f, &g); end
          end
        RBI
        assert_empty(res.conflicts)
      end
    end

    def test_merge_methods_with_same_forwarding_params
      tree1 = parse_rbi(<<~RBI)
        class Foo
          def m1(...); end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class Foo
          def m1(...); end
        end
      RBI

      res = tree1.merge(tree2)

      assert_equal(<<~RBI, res.string)
        class Foo
          def m1(...); end
        end
      RBI
      assert_empty(res.conflicts)
    end

    def test_merge_methods_with_forwarding_params_and_same_arity
      tree1 = parse_rbi(<<~RBI)
        class Foo
          def foo(a, ...); end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class Foo
          sig { params(a: Integer, rest: T.untyped).void }
          def foo(a, *rest); end
        end
      RBI

      res = tree1.merge(tree2)

      assert_equal(<<~RBI, res.string)
        class Foo
          <<<<<<< left
          def foo(a, ...); end
          =======
          sig { params(a: Integer, rest: T.untyped).void }
          def foo(a, *rest); end
          >>>>>>> right
        end
      RBI
      refute_empty(res.conflicts)
    end

    def test_merge_methods_with_forwarding_params
      tree1 = parse_rbi(<<~RBI)
        class Foo
          def m1(...); end
          def m2(*args, **kwargs, &block); end
          def m3(...); end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class Foo
          def m1(*args, **kwargs, &block); end
          def m2(...); end

          sig { params(rest: Integer, opts: String, blk: T.proc.void).void }
          def m3(*rest, **opts, &blk); end
        end
      RBI

      res = tree1.merge(tree2)

      assert_equal(<<~RBI, res.string)
        class Foo
          <<<<<<< left
          def m1(...); end
          def m2(*args, **kwargs, &block); end
          def m3(...); end
          =======
          def m1(*args, **kwargs, &block); end
          def m2(...); end

          sig { params(rest: Integer, opts: String, blk: T.proc.void).void }
          def m3(*rest, **opts, &blk); end
          >>>>>>> right
        end
      RBI
      refute_empty(res.conflicts)
    end

    def test_merge_methods_with_anonymous_params_and_sigs
      tree1 = parse_rbi(<<~RBI)
        class Foo
          sig { params("*": Integer, "**": String).void }
          def m1(*, **); end

          sig { params(a: Integer).returns(String) }
          def m2(*a); end

          def m3(*); end

          sig do
            params(
              a: Integer,
              b: String,
              "*": Float,
              d: Symbol,
              e: T::Boolean,
              "**": T::Hash[String, Integer],
              "&": T.proc.void
            ).void
          end
          def m4(a, b = nil, *, d:, e: nil, **, &); end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class Foo
          sig { params(a: Integer, b: String).void }
          def m1(*a, **b); end

          sig { params("*": Integer).returns(String) }
          def m2(*); end

          sig { params(a: Integer).void }
          def m3(*a); end

          sig do
            params(
              a: Integer,
              b: String,
              c: Float,
              d: Symbol,
              e: T::Boolean,
              f: T::Hash[String, Integer],
              g: T.proc.void
            ).void
          end
          def m4(a, b = nil, *c, d:, e: nil, **f, &g); end
        end
      RBI

      res = tree1.merge(tree2)

      assert_equal(<<~RBI, res.string)
        class Foo
          sig { params(a: Integer, b: String).void }
          def m1(*a, **b); end

          sig { params(a: Integer).returns(String) }
          def m2(*a); end

          sig { params(a: Integer).void }
          def m3(*a); end

          sig { params(a: Integer, b: String, c: Float, d: Symbol, e: T::Boolean, f: T::Hash[String, Integer], g: T.proc.void).void }
          def m4(a, b = nil, *c, d:, e: nil, **f, &g); end
        end
      RBI
      assert_empty(res.conflicts)
    end

    def test_merge_methods_with_anonymous_params_creates_conflicts
      tree1 = parse_rbi(<<~RBI)
        class Foo
          def m1(_a, b, _c); end

          sig { params(a: Integer).void }
          def m2(a); end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class Foo
          def m1(a, _b, c); end

          sig { params(_a: String).void }
          def m2(_a); end
        end
      RBI

      res = tree1.merge(tree2)

      assert_equal(<<~RBI, res.string)
        class Foo
          <<<<<<< left
          def m1(_a, b, _c); end

          sig { params(a: Integer).void }
          def m2(a); end
          =======
          def m1(a, _b, c); end

          sig { params(_a: String).void }
          def m2(_a); end
          >>>>>>> right
        end
      RBI
      refute_empty(res.conflicts)
    end

    def test_merge_methods_without_sig_adopts_params_and_sig_from_other
      tree1 = parse_rbi(<<~RBI)
        class Foo
          def foo(value); end
          def bar(value); end
        end
      RBI

      tree2 = parse_rbi(<<~RBI)
        class Foo
          sig { params(a_different_name: String).void }
          def foo(a_different_name); end

          sig { params("*": String).void }
          def bar(*); end
        end
      RBI

      res = tree1.merge(tree2)

      assert_equal(<<~RBI, res.string)
        class Foo
          sig { params(a_different_name: String).void }
          def foo(a_different_name); end

          sig { params("*": String).void }
          def bar(*); end
        end
      RBI
      assert_empty(res.conflicts)
    end

    def test_merge_many_trees_into_scopes_added_by_earlier_trees
      res = merge_all(<<~RBI1, <<~RBI2, <<~RBI3)
        class Foo
          def a; end
        end
      RBI1
        class Foo
          def b; end
        end
      RBI2
        class Foo
          def c; end
        end
      RBI3

      assert_equal(<<~RBI, res.string)
        class Foo
          def a; end
          def b; end
          def c; end
        end
      RBI
      assert_empty(res.conflicts)
    end

    def test_merge_many_trees_into_nested_scopes_added_by_earlier_trees
      res = merge_all(<<~RBI1, <<~RBI2)
        module A
          class B; end
        end
      RBI1
        class A::B
          def m; end
        end
      RBI2

      assert_equal(<<~RBI, res.string)
        module A
          class B
            def m; end
          end
        end
      RBI
      assert_empty(res.conflicts)
    end

    def test_merge_many_trees_does_not_merge_a_tree_with_itself
      reopened = <<~RBI
        class Foo
          def a; end
        end

        class Foo
          def b; end
        end
      RBI

      res = merge_all(reopened)
      assert_equal(reopened, res.string)

      res = merge_all(reopened, <<~RBI)
        class Foo
          def c; end
        end
      RBI

      assert_equal(<<~RBI, res.string)
        class Foo
          def a; end
        end

        class Foo
          def b; end
          def c; end
        end
      RBI
      assert_empty(res.conflicts)
    end

    def test_merge_many_trees_uses_last_definition_in_tree_order
      res = merge_all(<<~RBI1, <<~RBI2, <<~RBI3)
        module A; end
      RBI1
        class A::B; end

        module A
          class B; end
        end
      RBI2
        class A::B
          def m; end
        end
      RBI3

      assert_equal(<<~RBI, res.string)
        module A
          class B; end
        end

        class A::B
          def m; end
        end
      RBI
      assert_empty(res.conflicts)
    end

    def test_merge_many_trees_after_a_conflict
      res = merge_all(<<~RBI1, <<~RBI2, <<~RBI3)
        class Foo
          def m; end
        end
      RBI1
        class Foo
          def m(a); end
        end
      RBI2
        class Foo
          def n; end
        end
      RBI3

      assert_equal(<<~RBI, res.string)
        class Foo
          <<<<<<< left
          def m; end
          =======
          def m(a); end
          >>>>>>> right
          def n; end
        end
      RBI
      assert_equal(1, res.conflicts.size)
    end

    def test_merge_many_trees_after_a_scope_conflict
      res = merge_all(<<~RBI1, <<~RBI2, <<~RBI3)
        class Foo < A
          def m; end
        end
      RBI1
        class Foo < B
          def n; end
        end
      RBI2
        class Foo < B
          def o; end
        end
      RBI3

      assert_equal(<<~RBI, res.string)
        <<<<<<< left
        class Foo < A
        =======
        class Foo < B
        >>>>>>> right
          def m; end
          def n; end
        end

        class Foo < B
          def o; end
        end
      RBI
      assert_equal(1, res.conflicts.size)
    end

    def test_merge_many_trees_after_keep_right_replaces_a_node
      res = merge_all(<<~RBI1, <<~RBI2, <<~RBI3, keep: Rewriters::Merge::Keep::RIGHT)
        class Foo
          def m; end
        end
      RBI1
        class Foo
          def m(a); end
        end
      RBI2
        class Foo
          def m(a, b); end
          def n; end
        end
      RBI3

      assert_equal(<<~RBI, res.string)
        class Foo
          def m(a, b); end
          def n; end
        end
      RBI
      assert_empty(res.conflicts)
    end

    def test_merge_many_trees_after_keep_right_replaces_a_scope_header
      res = merge_all(<<~RBI1, <<~RBI2, <<~RBI3, keep: Rewriters::Merge::Keep::RIGHT)
        class Foo < A
          def m; end
        end
      RBI1
        class Foo < B
          def n; end
        end
      RBI2
        class Foo < B
          def o; end
        end
      RBI3

      assert_equal(<<~RBI, res.string)
        class Foo < B
          def m; end
          def n; end
          def o; end
        end
      RBI
      assert_empty(res.conflicts)
    end

    def test_merge_many_trees_keep_left
      res = merge_all(<<~RBI1, <<~RBI2, <<~RBI3, keep: Rewriters::Merge::Keep::LEFT)
        class Foo < A
          def m; end
        end
      RBI1
        class Foo < B
          def m(a); end
        end
      RBI2
        class Foo < A
          def m(b); end
          def n; end
        end
      RBI3

      assert_equal(<<~RBI, res.string)
        class Foo < A
          def m; end
          def n; end
        end
      RBI
      assert_empty(res.conflicts)
    end

    def test_merge_many_trees_gives_same_result_as_indexing_output_before_each_merge
      sequences = [
        ["class Foo\n  def a; end\nend", "class Foo\n  def b; end\nend", "class Foo\n  def c; end\nend"],
        ["module A\n  class B; end\nend", "class A::B\n  def m; end\nend",
"module A\n  class B\n    def n; end\n  end\nend"],
        ["class Foo\n  def a; end\nend\nclass Foo\n  def b; end\nend", "class Foo\n  def c; end\nend",
"class Foo; end"],
        ["module A; end", "class A::B; end\nmodule A\n  class B; end\nend", "class A::B\n  def m; end\nend"],
        ["class Foo\n  def m; end\nend", "class Foo\n  def m(a); end\nend",
"class Foo\n  def m(b); end\n  def n; end\nend"],
        ["class Foo < A\n  def m; end\nend", "class Foo < B\n  def n; end\nend", "class Foo < A\n  def o; end\nend"],
        ["class Foo < A\n  def m; end\nend", "class Foo < B\n  def n; end\nend", "class Foo < B\n  def o; end\nend"],
        ["Foo = 1", "class Foo\n  def m; end\nend", "class Foo\n  def n; end\nend", "Foo = 1"],
        ["class Foo\n  attr_reader :a\nend", "class Foo\n  attr_accessor :a, :b\nend",
"class Foo\n  attr_writer :b\nend"],
        [
          "class Foo\n  include A\n  extend T::Sig\nend",
          "class Foo\n  include A, B\n  sig { void }\n  def m; end\nend",
          "class Foo\n  include B\n  def m; end\n  class << self\n    def s; end\n  end\nend",
          "class Foo\n  class << self\n    def s(a); end\n    def t; end\n  end\nend",
        ],
        [
          "class Foo < T::Struct\n  const :a, Integer\nend\nclass Bar < T::Enum\n  enums do\n    A = new\n  end\nend",
          "class Foo < T::Struct\n  prop :a, Integer\n  const :b, String\nend\n" \
            "class Bar < T::Enum\n  enums do\n    B = new\n  end\nend",
          "class Foo < T::Struct\n  const :b, String\nend\n" \
            "class Bar < T::Enum\n  enums do\n    A = new\n    C = new\n  end\nend",
        ],
      ]

      [Rewriters::Merge::Keep::NONE, Rewriters::Merge::Keep::LEFT, Rewriters::Merge::Keep::RIGHT].each do |keep|
        sequences.each do |sources|
          res = merge_all(*sources, keep: keep)

          expected = MergeTree.new
          sources.each do |source|
            merger = Rewriters::Merge::TreeMerger.new(expected, keep: keep)
            merger.visit(parse_rbi(source))
            expected.conflicts.concat(merger.conflicts)
          end

          assert_equal(expected.string, res.string, "Merging #{sources.inspect}")
          assert_equal(expected.conflicts.map(&:to_s), res.conflicts.map(&:to_s), "Merging #{sources.inspect}")
        end
      end
    end

    def test_merge_many_trees_does_not_index_output_before_each_merge
      rewriter = Rewriters::Merge.new

      index_calls = 0
      original_index = rewriter.tree.method(:index)
      rewriter.tree.define_singleton_method(:index) do
        index_calls += 1
        original_index.call
      end

      2000.times do |i|
        rewriter.merge(parse_rbi(<<~RBI))
          class Foo#{i}
            def m; end
          end
        RBI
      end

      assert_equal(2000, rewriter.tree.nodes.size)
      assert_operator(index_calls, :<=, 1)
    end

    private

    #: (*String sources, ?keep: Rewriters::Merge::Keep) -> MergeTree
    def merge_all(*sources, keep: Rewriters::Merge::Keep::NONE)
      rewriter = Rewriters::Merge.new(keep: keep)
      sources.each { |source| rewriter.merge(parse_rbi(source)) }
      rewriter.tree
    end
  end
end
