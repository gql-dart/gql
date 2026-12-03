import "package:gql/ast.dart";
import "package:gql_code_builder/src/common.dart";
import "package:gql_code_builder/src/utils/field_utils.dart";
import "package:test/test.dart";

void main() {
  const fragmentUrl = "package:example/fragments.graphql";

  group("fragmentSelectionsForField", () {
    test("preserves every level of a specialized named fragment path", () {
      var fragments = {
        "InvoiceFields__asInvoiceSummaryFull": const SourceSelections(
          url: fragmentUrl,
          selections: [],
        ),
      };
      var expectedName = "InvoiceFields__asInvoiceSummaryFull";

      for (final fieldName in ["invoices", "summary", "total"]) {
        fragments = fragmentSelectionsForField(
          fragments,
          FieldNode(name: NameNode(value: fieldName)),
        );
        expectedName = "${expectedName}_$fieldName";

        expect(fragments.keys, [expectedName]);
        expect(fragments[expectedName]!.url, fragmentUrl);
      }
    });

    test("uses the field alias while preserving the existing path", () {
      final fragments = fragmentSelectionsForField(
        {
          "LicenseFields__asLicense_statusMessage": const SourceSelections(
            url: fragmentUrl,
            selections: [],
          ),
        },
        const FieldNode(
          name: NameNode(value: "callToAction"),
          alias: NameNode(value: "cta"),
        ),
      );

      expect(fragments.keys, ["LicenseFields__asLicense_statusMessage_cta"]);
    });

    test("does not create specialized interfaces for inline fragments", () {
      final fragments = fragmentSelectionsForField(
        {
          "LicenseFields__asLicense_statusMessage": const SourceSelections(
            selections: [],
          ),
        },
        const FieldNode(name: NameNode(value: "cta")),
      );

      expect(fragments, isEmpty);
    });
  });
}
