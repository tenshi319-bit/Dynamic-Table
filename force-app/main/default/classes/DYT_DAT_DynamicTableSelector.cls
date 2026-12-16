/**
 * @description Acceso seguro a configuraciones, columnas y registros dinámicos.
 * @group DYT
 */
public with sharing class DYT_DAT_DynamicTableSelector {
  public static DYT_INF_TableConfiguration__mdt getConfiguration(
    String configName
  ) {
    DYT_INF_TableConfiguration__mdt configuration = DYT_INF_TableConfiguration__mdt.getInstance(
      configName
    );
    if (configuration == null) {
      throw new AuraHandledException('No existe la configuración solicitada.');
    }
    return configuration;
  }

  public static Map<String, Object> getMetadataTableData(
    DYT_INF_TableConfiguration__mdt configuration,
    Id parentId,
    Integer pageNumber
  ) {
    validateConfiguration(configuration);

    List<DYT_INF_TableColumns__mdt> columns = getColumns(configuration.Id);
    return new Map<String, Object>{
      'orgDomain' => System.URL.getOrgDomainUrl().toExternalForm(),
      'titleTable' => configuration.MasterLabel,
      'iconTable' => configuration.DYT_INF_Icon__c,
      'pageSize' => configuration.DYT_INF_PageSize__c,
      'columns' => columns,
      'records' => getRecords(configuration, columns, parentId, pageNumber)
    };
  }

  public static List<DYT_INF_TableColumns__mdt> getColumns(
    String configurationId
  ) {
    return [
      SELECT
        DYT_INF_Label__c,
        DYT_INF_FieldApiName__c,
        DYT_INF_DataType__c,
        DYT_INF_Format__c,
        DYT_INF_IsHyperlink__c,
        DYT_INF_ColumnOrder__c
      FROM DYT_INF_TableColumns__mdt
      WHERE DYT_INF_TableConfiguration__c = :configurationId
      WITH USER_MODE
      ORDER BY DYT_INF_ColumnOrder__c
    ];
  }

  @TestVisible
  private static List<SObject> getRecords(
    DYT_INF_TableConfiguration__mdt configuration,
    List<DYT_INF_TableColumns__mdt> columns,
    Id parentId,
    Integer pageNumber
  ) {
    validateConfiguration(configuration);
    validatePagination(pageNumber, configuration.DYT_INF_PageSize__c);

    String objectApiName = configuration.DYT_INF_ObjectApiName__c.trim();
    String relationshipField = configuration.DYT_INF_RelationshipField__c.trim();
    Schema.DescribeSObjectResult objectDescribe = getAccessibleObject(
      objectApiName
    );
    Map<String, Schema.SObjectField> fieldMap = objectDescribe.fields.getMap();

    validateAccessibleField(fieldMap, relationshipField);
    List<String> fieldNames = getAccessibleFieldNames(columns, fieldMap);

    Integer pageSize = (Integer) configuration.DYT_INF_PageSize__c;
    Integer offset = (pageNumber - 1) * pageSize;
    String query =
      'SELECT ' +
      String.join(fieldNames, ',') +
      ' FROM ' +
      objectDescribe.getName() +
      ' WHERE ' +
      relationshipField +
      ' = :parentId' +
      ' LIMIT :pageSize OFFSET :offset';

    try {
      return Database.query(query, AccessLevel.USER_MODE);
    } catch (QueryException queryError) {
      throw new AuraHandledException(
        'No fue posible consultar los registros configurados.'
      );
    }
  }

  private static void validateConfiguration(
    DYT_INF_TableConfiguration__mdt configuration
  ) {
    if (
      configuration == null ||
      String.isBlank(configuration.DYT_INF_ObjectApiName__c) ||
      String.isBlank(configuration.DYT_INF_RelationshipField__c) ||
      configuration.DYT_INF_PageSize__c == null ||
      configuration.DYT_INF_PageSize__c < 1
    ) {
      throw new AuraHandledException(
        'La configuración de tabla está incompleta o no es válida.'
      );
    }
  }

  private static void validatePagination(Integer pageNumber, Decimal pageSize) {
    if (pageNumber == null || pageNumber < 1) {
      throw new AuraHandledException(
        'El número de página debe ser mayor que cero.'
      );
    }
    if (pageSize == null || pageSize < 1) {
      throw new AuraHandledException(
        'El tamaño de página debe ser mayor que cero.'
      );
    }
  }

  private static Schema.DescribeSObjectResult getAccessibleObject(
    String objectApiName
  ) {
    Schema.SObjectType objectType = Schema.getGlobalDescribe()
      .get(objectApiName.toLowerCase());
    if (objectType == null) {
      throw new AuraHandledException('El objeto configurado no existe.');
    }

    Schema.DescribeSObjectResult objectDescribe = objectType.getDescribe();
    if (!objectDescribe.isAccessible()) {
      throw new AuraHandledException('No tiene acceso al objeto configurado.');
    }
    return objectDescribe;
  }

  private static List<String> getAccessibleFieldNames(
    List<DYT_INF_TableColumns__mdt> columns,
    Map<String, Schema.SObjectField> fieldMap
  ) {
    Set<String> fieldNames = new Set<String>{ 'Id' };
    if (columns == null || columns.isEmpty()) {
      return new List<String>(fieldNames);
    }

    for (DYT_INF_TableColumns__mdt column : columns) {
      if (String.isBlank(column.DYT_INF_FieldApiName__c)) {
        throw new AuraHandledException(
          'La configuración contiene una columna sin campo.'
        );
      }
      String fieldApiName = column.DYT_INF_FieldApiName__c.trim();
      validateAccessibleField(fieldMap, fieldApiName);
      fieldNames.add(fieldApiName);
    }
    return new List<String>(fieldNames);
  }

  private static void validateAccessibleField(
    Map<String, Schema.SObjectField> fieldMap,
    String fieldApiName
  ) {
    Schema.SObjectField fieldToken = fieldMap.get(fieldApiName.toLowerCase());
    if (fieldToken == null || !fieldToken.getDescribe().isAccessible()) {
      throw new AuraHandledException(
        'No tiene acceso a uno de los campos configurados.'
      );
    }
  }
}
