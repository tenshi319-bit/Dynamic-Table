@IsTest
public with sharing class DYT_DAT_DynamicTableSelectorTest {
  @TestSetup
  static void setupTestData() {
    Account parentAccount = new Account(Name = 'Dynamic table parent');
    insert parentAccount;
    insert new Contact(
      FirstName = 'Dynamic table',
      LastName = 'Dynamic table child',
      AccountId = parentAccount.Id
    );
  }

  @IsTest
  static void getRecordsReturnsConfiguredRecords() {
    Account parentAccount = [
      SELECT Id
      FROM Account
      LIMIT 1
    ];
    DYT_INF_TableConfiguration__mdt configuration = buildConfiguration(
      'Contact',
      'AccountId',
      10
    );
    List<DYT_INF_TableColumns__mdt> columns = new List<DYT_INF_TableColumns__mdt>{
      buildColumn('LastName')
    };

    Test.startTest();
    List<SObject> records = DYT_DAT_DynamicTableSelector.getRecords(
      configuration,
      columns,
      parentAccount.Id,
      1
    );
    Test.stopTest();

    System.assertEquals(
      1,
      records.size(),
      'Debe retornar el registro relacionado.'
    );
    System.assertEquals(
      'Dynamic table child',
      records[0].get('LastName'),
      'Debe retornar el campo configurado.'
    );
  }

  @IsTest
  static void getRecordsRejectsInaccessibleField() {
    Account parentAccount = [
      SELECT Id
      FROM Account
      LIMIT 1
    ];
    DYT_INF_TableConfiguration__mdt configuration = buildConfiguration(
      'Contact',
      'AccountId',
      10
    );
    List<DYT_INF_TableColumns__mdt> columns = new List<DYT_INF_TableColumns__mdt>{
      buildColumn('FieldThatDoesNotExist__c')
    };
    AuraHandledException caughtError;

    try {
      DYT_DAT_DynamicTableSelector.getRecords(
        configuration,
        columns,
        parentAccount.Id,
        1
      );
    } catch (AuraHandledException error) {
      caughtError = error;
    }

    System.assertNotEquals(
      null,
      caughtError,
      'Debe rechazar campos que no pertenecen al objeto.'
    );
  }

  private static DYT_INF_TableConfiguration__mdt buildConfiguration(
    String objectApiName,
    String relationshipField,
    Decimal pageSize
  ) {
    return new DYT_INF_TableConfiguration__mdt(
      DYT_INF_ObjectApiName__c = objectApiName,
      DYT_INF_RelationshipField__c = relationshipField,
      DYT_INF_PageSize__c = pageSize
    );
  }

  private static DYT_INF_TableColumns__mdt buildColumn(String fieldApiName) {
    return new DYT_INF_TableColumns__mdt(
      DYT_INF_FieldApiName__c = fieldApiName
    );
  }
}
