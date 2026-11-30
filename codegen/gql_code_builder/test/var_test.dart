import "package:code_builder/code_builder.dart";
import "package:gql/language.dart";
import "package:gql_code_builder/source.dart";
import "package:gql_code_builder/var.dart";
import "package:test/test.dart";

void main() {
  test("keeps a scalar mapped to raw Value required when non-null", () {
    final schema = SourceNode(
      url: "schema.graphql",
      document: parseString("""
        scalar Wrapped
        type Query { value(first: Wrapped!, second: Wrapped): String }
      """),
    );
    final operation = SourceNode(
      url: "operation.graphql",
      document: parseString(r"""
        query Example($first: Wrapped!, $second: Wrapped) {
          value(first: $first, second: $second)
        }
      """),
    );
    final library = buildVarLibrary(
      operation,
      schema,
      "operation.var.gql.g.dart",
      {
        "Wrapped":
            refer("Value", "package:gql_tristate_value/gql_tristate_value.dart")
      },
      TriStateValueConfig.never,
      true,
    );
    final factory =
        library.body.whereType<Class>().single.constructors.singleWhere(
              (constructor) => constructor.name == "create",
            );

    expect(factory.optionalParameters.map((p) => p.required), [true, false]);
    expect(factory.optionalParameters.map((p) => p.defaultTo),
        everyElement(isNull));
  });
}
