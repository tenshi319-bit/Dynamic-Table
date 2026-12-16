@IsTest
public with sharing class DYT_DAT_DynamicTableDataSaverTest {
  @TestSetup
  static void setupData() {
    insert new List<Account>{
      new Account(Name = 'Acc OK 1'),
      new Account(Name = 'Acc OK 2'),
      new Account(Name = 'Acc Will Fail')
    };
  }

  private static List<Account> baseAccounts() {
    return [SELECT Id, Name FROM Account ORDER BY CreatedDate ASC LIMIT 3];
  }

  @IsTest
  static void updateRecordsUpdatesAllRecords() {
    List<Account> accs = baseAccounts();
    DYT_INF_TableConfiguration__mdt configuration = buildConfiguration();
    List<DYT_INF_TableColumns__mdt> columns = new List<DYT_INF_TableColumns__mdt>{
      buildColumn('Name')
    };

    List<SObject> toUpdate = new List<SObject>{
      new Account(Id = accs[0].Id, Name = 'OK 1'),
      new Account(Id = accs[1].Id, Name = 'OK 2'),
      new Account(Id = accs[2].Id, Name = 'OK 3')
    };

    Test.startTest();
    DYT_DAT_DynamicTableDataSaver.UpdateResponse response = DYT_DAT_DynamicTableDataSaver.updateRecords(
      configuration,
      columns,
      toUpdate
    );
    Test.stopTest();

    List<Account> updatedAccounts = [
      SELECT Id, Name
      FROM Account
      WHERE Id IN :new Set<Id>{ accs[0].Id, accs[1].Id, accs[2].Id }
      ORDER BY Id
    ];
    System.assertEquals(
      3,
      response.successCount,
      'Debe confirmar las tres actualizaciones.'
    );
    System.assertEquals(0, response.errorCount, 'No debe reportar errores.');
    System.assertEquals(
      3,
      updatedAccounts.size(),
      'Debe actualizar los tres registros.'
    );
  }

  @IsTest
  static void updateRecordsReportsPartialFailures() {
    List<Account> accs = baseAccounts();
    DYT_INF_TableConfiguration__mdt configuration = buildConfiguration();
    List<DYT_INF_TableColumns__mdt> columns = new List<DYT_INF_TableColumns__mdt>{
      buildColumn('Name')
    };

    Account ok = new Account(Id = accs[0].Id, Name = 'OK by DML');
    Account bad = new Account(Id = accs[1].Id);
    bad.put('Name', null);

    Test.startTest();
    DYT_DAT_DynamicTableDataSaver.UpdateResponse response = DYT_DAT_DynamicTableDataSaver.updateRecords(
      configuration,
      columns,
      new List<SObject>{ ok, bad }
    );
    Test.stopTest();

    System.assertEquals(
      1,
      response.successCount,
      'Debe haber una actualización exitosa.'
    );
    System.assertEquals(
      1,
      response.errorCount,
      'Debe haber un error de actualización.'
    );
    System.assert(
      response.errors != null && response.errors.size() == 1,
      'Debe incluir el detalle del registro fallido.'
    );
    System.assertEquals(
      bad.Id,
      response.errors[0].get('Id'),
      'Debe identificar el registro fallido.'
    );
  }

  @IsTest
  static void updateRecordsRejectsEmptyInput() {
    AuraHandledException caughtError;

    try {
      DYT_DAT_DynamicTableDataSaver.updateRecords(
        buildConfiguration(),
        new List<DYT_INF_TableColumns__mdt>{ buildColumn('Name') },
        new List<SObject>()
      );
    } catch (AuraHandledException error) {
      caughtError = error;
    }

    System.assertNotEquals(null, caughtError, 'Debe rechazar una lista vacía.');
  }

  @IsTest
  static void updateRecordsRejectsUnconfiguredFields() {
    Account accountRecord = baseAccounts()[0];
    AuraHandledException caughtError;

    try {
      DYT_DAT_DynamicTableDataSaver.updateRecords(
        buildConfiguration(),
        new List<DYT_INF_TableColumns__mdt>{ buildColumn('Name') },
        new List<SObject>{
          new Account(Id = accountRecord.Id, Phone = '555-0100')
        }
      );
    } catch (AuraHandledException error) {
      caughtError = error;
    }

    System.assertNotEquals(
      null,
      caughtError,
      'Debe rechazar campos no incluidos en la configuración.'
    );
  }

  @IsTest
  static void updateRecordsRejectsMissingConfiguration() {
    AuraHandledException caughtError;

    try {
      DYT_DAT_DynamicTableDataSaver.updateRecords(
        'DYT_MissingConfiguration',
        new List<SObject>{ new Account(Name = 'Not updated') }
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

  private static DYT_INF_TableConfiguration__mdt buildConfiguration() {
    return new DYT_INF_TableConfiguration__mdt(
      DYT_INF_ExecutionMode__c = 'Metadata',
      DYT_INF_ObjectApiName__c = 'Account'
    );
  }

  private static DYT_INF_TableColumns__mdt buildColumn(String fieldApiName) {
    return new DYT_INF_TableColumns__mdt(
      DYT_INF_FieldApiName__c = fieldApiName
    );
  }
}
