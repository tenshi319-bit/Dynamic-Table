@IsTest
public with sharing class DYT_APP_DynamicTableTest implements DYT_APP_DynamicTableProvider {
  public Map<String, Object> getTableData(
    Id parentId,
    Integer pageSize,
    Integer pageNumber
  ) {
    return new Map<String, Object>{
      'parentId' => parentId,
      'pageSize' => pageSize,
      'pageNumber' => pageNumber
    };
  }

  @IsTest
  static void getTableDataRejectsBlankConfiguration() {
    AuraHandledException caughtError;

    try {
      DYT_APP_DynamicTable.getTableData(' ', UserInfo.getUserId(), 1);
    } catch (AuraHandledException error) {
      caughtError = error;
    }

    System.assertNotEquals(
      null,
      caughtError,
      'Debe rechazar una configuración vacía.'
    );
  }

  @IsTest
  static void getTableDataRejectsInvalidPageNumber() {
    AuraHandledException caughtError;

    try {
      DYT_APP_DynamicTable.getTableData('DYT_Config', UserInfo.getUserId(), 0);
    } catch (AuraHandledException error) {
      caughtError = error;
    }

    System.assertNotEquals(
      null,
      caughtError,
      'Debe rechazar una página menor que uno.'
    );
  }

  @IsTest
  static void getTableDataRejectsMissingConfiguration() {
    AuraHandledException caughtError;

    try {
      DYT_APP_DynamicTable.getTableData(
        'DYT_ConfigurationThatDoesNotExist',
        UserInfo.getUserId(),
        1
      );
    } catch (AuraHandledException error) {
      caughtError = error;
    }

    System.assertNotEquals(
      null,
      caughtError,
      'Debe rechazar una configuración inexistente.'
    );
  }

  @IsTest
  static void getTableDataUsesMetadataMode() {
    Account parentAccount = new Account(Name = 'Metadata parent');
    insert parentAccount;
    DYT_INF_TableConfiguration__mdt configuration = buildConfiguration(
      'Metadata',
      null,
      'Account',
      'Id',
      10
    );

    Test.startTest();
    Map<String, Object> result = DYT_APP_DynamicTable.getTableData(
      configuration,
      parentAccount.Id,
      1
    );
    Test.stopTest();

    System.assertEquals(
      parentAccount.Id,
      ((List<SObject>) result.get('records'))[0].Id,
      'Debe consultar registros con el modo Metadata.'
    );
  }

  @IsTest
  static void getTableDataUsesProviderMode() {
    DYT_INF_TableConfiguration__mdt configuration = buildConfiguration(
      'ApexClass',
      'DYT_APP_DynamicTableTest',
      null,
      null,
      25
    );
    Id parentId = UserInfo.getUserId();

    Test.startTest();
    Map<String, Object> result = DYT_APP_DynamicTable.getTableData(
      configuration,
      parentId,
      2
    );
    Test.stopTest();

    System.assertEquals(
      parentId,
      result.get('parentId'),
      'Debe entregar el registro padre al provider.'
    );
    System.assertEquals(
      25,
      result.get('pageSize'),
      'Debe entregar el tamaño de página al provider.'
    );
  }

  @IsTest
  static void getTableDataRejectsInvalidExecutionMode() {
    DYT_INF_TableConfiguration__mdt configuration = buildConfiguration(
      'Invalid',
      null,
      null,
      null,
      10
    );
    AuraHandledException caughtError;

    try {
      DYT_APP_DynamicTable.getTableData(configuration, UserInfo.getUserId(), 1);
    } catch (AuraHandledException error) {
      caughtError = error;
    }

    System.assertNotEquals(
      null,
      caughtError,
      'Debe rechazar modos de ejecución desconocidos.'
    );
  }

  private static DYT_INF_TableConfiguration__mdt buildConfiguration(
    String executionMode,
    String providerClassName,
    String objectApiName,
    String relationshipField,
    Decimal pageSize
  ) {
    return new DYT_INF_TableConfiguration__mdt(
      DYT_INF_ExecutionMode__c = executionMode,
      DYT_INF_ApexClassName__c = providerClassName,
      DYT_INF_ObjectApiName__c = objectApiName,
      DYT_INF_RelationshipField__c = relationshipField,
      DYT_INF_PageSize__c = pageSize
    );
  }
}
