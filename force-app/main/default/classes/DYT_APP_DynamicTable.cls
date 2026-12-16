/**
 * @description       : Clase de servicio del componente Dynamic Table para mostrar registros en el componente Lightning
 * @author            : Angel Fuertes Gomez
 * @group             : DYT
 * @last modified on  : 11-12-2025
 * @last modified by  : Angel Fuertes Gomez
 **/
public with sharing class DYT_APP_DynamicTable {
  /**
   * @description Método principal que usa el componente Dynamic Table
   * @author Angel Fuertes Gomez | 11-12-2025
   * @param configName
   * @param parentId
   * @param pageNumber
   * @return Map<String, Object>
   **/
  @AuraEnabled(cacheable=true)
  public static Map<String, Object> getTableData(
    String configName,
    Id parentId,
    Integer pageNumber
  ) {
    validateInput(configName, parentId, pageNumber);

    DYT_INF_TableConfiguration__mdt tableConfiguration = DYT_DAT_DynamicTableSelector.getConfiguration(
      configName.trim()
    );
    return getTableData(tableConfiguration, parentId, pageNumber);
  }

  @TestVisible
  private static Map<String, Object> getTableData(
    DYT_INF_TableConfiguration__mdt tableConfiguration,
    Id parentId,
    Integer pageNumber
  ) {
    switch on tableConfiguration.DYT_INF_ExecutionMode__c {
      when 'Metadata' {
        return DYT_DAT_DynamicTableSelector.getMetadataTableData(
          tableConfiguration,
          parentId,
          pageNumber
        );
      }
      when 'ApexClass' {
        DYT_APP_DynamicTableProvider provider = createProvider(
          tableConfiguration.DYT_INF_ApexClassName__c
        );
        Map<String, Object> results = provider.getTableData(
          parentId,
          (Integer) tableConfiguration.DYT_INF_PageSize__c,
          pageNumber
        );
        if (results == null) {
          throw new AuraHandledException(
            'El provider devolvió una respuesta inválida.'
          );
        }
        return results;
      }
      when else {
        throw new AuraHandledException(
          'El modo de ejecución configurado no es válido.'
        );
      }
    }
  }

  private static void validateInput(
    String configName,
    Id parentId,
    Integer pageNumber
  ) {
    if (String.isBlank(configName)) {
      throw new AuraHandledException(
        'El nombre de la configuración es obligatorio.'
      );
    }
    if (parentId == null) {
      throw new AuraHandledException(
        'El identificador del registro padre es obligatorio.'
      );
    }
    if (pageNumber == null || pageNumber < 1) {
      throw new AuraHandledException(
        'El número de página debe ser mayor que cero.'
      );
    }
  }

  private static DYT_APP_DynamicTableProvider createProvider(
    String providerClassName
  ) {
    if (String.isBlank(providerClassName)) {
      throw new AuraHandledException(
        'La clase provider configurada es obligatoria.'
      );
    }

    Type providerType = Type.forName(providerClassName.trim());
    if (providerType == null) {
      throw new AuraHandledException(
        'La clase provider configurada no existe.'
      );
    }

    try {
      return (DYT_APP_DynamicTableProvider) providerType.newInstance();
    } catch (TypeException providerError) {
      throw new AuraHandledException(
        'No se pudo inicializar la clase provider configurada.'
      );
    }
  }
}
