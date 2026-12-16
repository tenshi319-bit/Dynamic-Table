/**
 * @description       : Clase que extiende la funcionalidad del componente Dynamic Table para actualizar registros modificados desde el componente
 * @author            : Angel Fuertes Gomez
 * @group             : DYT
 * @last modified on  : 12-13-2025
 * @last modified by  : Angel Fuertes Gomez
 **/
public with sharing class DYT_DAT_DynamicTableDataSaver {
  /**
   * @description Clase wrapper para regresar los resultados
   **/
  public class UpdateResponse {
    @AuraEnabled
    public Integer successCount;
    @AuraEnabled
    public Integer errorCount;
    @AuraEnabled
    public List<Map<String, String>> errors;
  }
  /**
   * @description Método principal que usa el componente Dynamic Table para actualizar registros modificados desde el componente
   * @author Angel Fuertes Gomez | 12-13-2025
   * @param records
   * @return UpdateResponse
   **/
  @AuraEnabled
  public static UpdateResponse updateRecords(
    String configName,
    List<SObject> records
  ) {
    if (String.isBlank(configName)) {
      throw new AuraHandledException(
        'El nombre de la configuración es obligatorio.'
      );
    }

    DYT_INF_TableConfiguration__mdt configuration = DYT_DAT_DynamicTableSelector.getConfiguration(
      configName.trim()
    );
    return updateRecords(
      configuration,
      DYT_DAT_DynamicTableSelector.getColumns(configuration.Id),
      records
    );
  }

  @TestVisible
  private static UpdateResponse updateRecords(
    DYT_INF_TableConfiguration__mdt configuration,
    List<DYT_INF_TableColumns__mdt> columns,
    List<SObject> records
  ) {
    if (records == null || records.isEmpty()) {
      throw new AuraHandledException(
        'Debe enviar al menos un registro para actualizar.'
      );
    }

    validateRecords(configuration, columns, records);

    try {
      Database.SaveResult[] results = Database.update(
        records,
        false,
        AccessLevel.USER_MODE
      );
      return buildUpdateResponse(results, records);
    } catch (DmlException updateError) {
      throw new AuraHandledException(
        'No fue posible procesar la actualización de registros.'
      );
    }
  }

  private static void validateRecords(
    DYT_INF_TableConfiguration__mdt configuration,
    List<DYT_INF_TableColumns__mdt> columns,
    List<SObject> records
  ) {
    if (
      configuration == null ||
      configuration.DYT_INF_ExecutionMode__c != 'Metadata' ||
      String.isBlank(configuration.DYT_INF_ObjectApiName__c)
    ) {
      throw new AuraHandledException(
        'La configuración no permite actualizar registros.'
      );
    }

    String configuredObjectName = configuration.DYT_INF_ObjectApiName__c.toLowerCase();
    Set<String> allowedFields = new Set<String>{ 'id' };
    if (columns != null) {
      for (DYT_INF_TableColumns__mdt column : columns) {
        if (String.isBlank(column.DYT_INF_FieldApiName__c)) {
          throw new AuraHandledException(
            'La configuración contiene una columna sin campo.'
          );
        }
        allowedFields.add(column.DYT_INF_FieldApiName__c.toLowerCase());
      }
    }

    for (SObject record : records) {
      if (
        record == null ||
        record.getSObjectType().getDescribe().getName().toLowerCase() !=
        configuredObjectName ||
        record.get('Id') == null
      ) {
        throw new AuraHandledException(
          'Los registros enviados no corresponden a la configuración.'
        );
      }

      for (String fieldName : record.getPopulatedFieldsAsMap().keySet()) {
        if (!allowedFields.contains(fieldName.toLowerCase())) {
          throw new AuraHandledException(
            'Se intentó actualizar un campo no configurado.'
          );
        }
      }
    }
  }
  /**
   * @description Método que procesa los resultados del update y construye la respuesta
   * @author Angel Fuertes Gomez | 12-13-2025
   * @param results
   * @param records
   * @return UpdateResponse
   **/
  private static UpdateResponse buildUpdateResponse(
    Database.SaveResult[] results,
    List<SObject> records
  ) {
    UpdateResponse resp = new UpdateResponse();
    resp.errors = new List<Map<String, String>>();
    Integer success = 0;
    Integer errors = 0;
    for (Integer i = 0; i < results.size(); i++) {
      Database.SaveResult sr = results[i];
      if (sr.isSuccess()) {
        success++;
      } else {
        errors++;
        String idRegistroErroneo = (String) records[i].get('Id');
        for (Database.Error errorActualizacion : sr.getErrors()) {
          Map<String, String> errorADevolver = new Map<String, String>();
          errorADevolver.put('Id', idRegistroErroneo);
          errorADevolver.put('Message', errorActualizacion.getMessage());
          resp.errors.add(errorADevolver);
        }
      }
    }
    resp.successCount = success;
    resp.errorCount = errors;
    return resp;
  }
}
