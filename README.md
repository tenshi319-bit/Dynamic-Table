# Dynamic Table for Salesforce

`dytPreDynamicTable` es un Lightning Web Component configurable que muestra
registros relacionados en una tabla editable, con paginación, formatos por
columna y controles de seguridad en modo usuario.

El componente puede obtener los datos de dos formas:

- **Metadata:** define el objeto, la relación, las columnas y los formatos en
  Custom Metadata.
- **Apex:** define una clase provider para un proceso de obtención de datos personalizado.

## Contenido

- [Características](#características)
- [Arquitectura](#arquitectura)
- [Requisitos](#requisitos)
- [Instalación](#instalación)
- [Crear una tabla por metadata](#crear-una-tabla-por-metadata)
- [Crear una tabla por Apex](#crear-una-tabla-por-apex)
- [Formatos de columnas](#formatos-de-columnas)
- [Agregar el componente](#agregar-el-componente)
- [Lightning Out y Visualforce](#lightning-out-y-visualforce)
- [Seguridad y limitaciones](#seguridad-y-limitaciones)
- [Validación](#validación)
- [Solución de problemas](#solución-de-problemas)
- [Referencias](#referencias)

## Características

- Consulta dinámica de objetos estándar o personalizados.
- Configuración por Custom Metadata.
- Provider Apex para lógica personalizada.
- Paginación por servidor.
- Edición inline con actualización parcial.
- Formatos JSON por tipo de columna.
- Compatibilidad con moneda, fecha, número, porcentaje, URL y ubicación.
- Estados de carga, vacío, error y guardado.
- Uso de `AccessLevel.USER_MODE`.
- Compatibilidad con Record Page, App Page, Home Page, Flow Screen,
  Experience Cloud, otro LWC, Aura y Lightning Out.

## Arquitectura

| Componente                        | Responsabilidad                                                    |
| --------------------------------- | ------------------------------------------------------------------ |
| `dytPreDynamicTable`              | Presentación, paginación, edición y estados de UI.                 |
| `DYT_APP_DynamicTable`            | Entrada Aura, validación y selección del modo de ejecución.        |
| `DYT_APP_DynamicTableProvider`    | Contrato para providers Apex personalizados.                       |
| `DYT_DAT_DynamicTableSelector`    | Lectura de metadata, validación del esquema y consultas dinámicas. |
| `DYT_DAT_DynamicTableDataSaver`   | Actualización segura de registros configurados por metadata.       |
| `DYT_INF_TableConfiguration__mdt` | Configuración general de una tabla.                                |
| `DYT_INF_TableColumns__mdt`       | Definición de columnas, tipos y formatos.                          |

La capa `APP` no consulta registros directamente. La capa `DAT` concentra el
acceso a datos y aplica validaciones de objeto, campos y permisos.

## Requisitos

- Salesforce CLI (`sf`) instalada.
- VS Code con Salesforce Extension Pack, opcional.
- Una organización Developer Edition, Sandbox o Scratch Org.
- Permisos para desplegar metadata.
- Permisos CRUD/FLS sobre los objetos y campos configurados.

Comprueba la CLI:

```bash
sf --version
```

## Instalación

### 1. Clonar o abrir el proyecto

```bash
git clone <URL_DEL_REPOSITORIO>
cd DynamicTable
```

Si ya tienes el proyecto localmente, abre la carpeta raíz.

### 2. Instalar dependencias

> **Nota:** `npm install` solo es necesario para desarrollar, ejecutar lint,
> pruebas Jest y formatear el código. No es necesario para instalar el
> componente en una organización Salesforce.

```bash
npm install
```

### 3. Autorizar una organización

```bash
sf org login web --alias MiOrg
```

### 4. Validar el despliegue

```bash
sf project deploy start \
  --target-org MiOrg \
  --manifest manifest/package.xml \
  --dry-run \
  --test-level RunSpecifiedTests \
  --tests DYT_APP_DynamicTableTest \
  --tests DYT_DAT_DynamicTableDataSaverTest \
  --tests DYT_DAT_DynamicTableSelectorTest
```

### 5. Desplegar

```bash
sf project deploy start \
  --target-org MiOrg \
  --manifest manifest/package.xml \
  --test-level RunSpecifiedTests \
  --tests DYT_APP_DynamicTableTest \
  --tests DYT_DAT_DynamicTableDataSaverTest \
  --tests DYT_DAT_DynamicTableSelectorTest
```

El manifiesto incluye los tipos de metadata, registros de ejemplo y la
aplicación Aura `dytPreLightningOutApp`.

Los registros de ejemplo tienen el prefijo `Sample_` y las etiquetas
`[Sample]`. Son opcionales: puedes eliminarlos después de crear tus propias
configuraciones sin afectar el funcionamiento del componente.

### Instalación para usuarios de la comunidad

Los usuarios que solo desean instalar el componente no necesitan Node.js,
npm, `package.json` ni ninguna dependencia JavaScript. El componente se
despliega mediante metadata de Salesforce.

Después de autorizar la organización:

```bash
sf project deploy start \
  --target-org MiOrg \
  --manifest manifest/package.xml \
  --test-level RunSpecifiedTests \
  --tests DYT_APP_DynamicTableTest \
  --tests DYT_DAT_DynamicTableDataSaverTest \
  --tests DYT_DAT_DynamicTableSelectorTest
```

Las dependencias npm no se incluyen en el despliegue y no afectan el tiempo de
ejecución del LWC. Solo se usan localmente para desarrollo y calidad de código.

## Crear una tabla por metadata

Este modo permite configurar una tabla sin crear una clase Apex por cada
objeto.

### 1. Crear la configuración

En **Setup > Custom Metadata Types**, abre
`DYT_INF_TableConfiguration` y crea un registro.

Campos:

| Campo                          | Obligatorio | Descripción                                                       |
| ------------------------------ | ----------: | ----------------------------------------------------------------- |
| `Label`                        |          Sí | Nombre visible del registro.                                      |
| `DeveloperName`                |          Sí | Identificador usado por `configName`.                             |
| `DYT_INF_ExecutionMode__c`     |          Sí | Use `Metadata`.                                                   |
| `DYT_INF_ObjectApiName__c`     |          Sí | API Name del objeto, por ejemplo `Opportunity`.                   |
| `DYT_INF_RelationshipField__c` |          Sí | Campo de relación con el registro padre, por ejemplo `AccountId`. |
| `DYT_INF_PageSize__c`          |          Sí | Cantidad de registros por página.                                 |
| `DYT_INF_Icon__c`              |          No | Icono SLDS, por ejemplo `standard:opportunity`.                   |
| `DYT_INF_ApexClassName__c`     |          No | Debe quedar vacío en modo Metadata.                               |

Ejemplo:

```xml
<CustomMetadata
  xmlns="http://soap.sforce.com/2006/04/metadata"
  xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
  xmlns:xsd="http://www.w3.org/2001/XMLSchema"
>
    <label>[Sample] Oportunidades</label>
    <protected>false</protected>
    <values>
        <field>DYT_INF_ExecutionMode__c</field>
        <value xsi:type="xsd:string">Metadata</value>
    </values>
    <values>
        <field>DYT_INF_ObjectApiName__c</field>
        <value xsi:type="xsd:string">Opportunity</value>
    </values>
    <values>
        <field>DYT_INF_RelationshipField__c</field>
        <value xsi:type="xsd:string">AccountId</value>
    </values>
    <values>
        <field>DYT_INF_PageSize__c</field>
        <value xsi:type="xsd:double">10.0</value>
    </values>
    <values>
        <field>DYT_INF_Icon__c</field>
        <value xsi:type="xsd:string">standard:opportunity</value>
    </values>
</CustomMetadata>
```

### 2. Crear las columnas

Crea un registro de `DYT_INF_TableColumns` por cada columna.

| Campo                           | Obligatorio | Descripción                                  |
| ------------------------------- | ----------: | -------------------------------------------- |
| `Label`                         |          Sí | Nombre visible de la columna.                |
| `DeveloperName`                 |          Sí | Identificador único del registro.            |
| `DYT_INF_TableConfiguration__c` |          Sí | Relación con la configuración creada.        |
| `DYT_INF_ColumnOrder__c`        |          Sí | Orden de aparición.                          |
| `DYT_INF_FieldApiName__c`       |          Sí | API Name del campo de SObject.               |
| `DYT_INF_DataType__c`           |          Sí | Tipo reconocido por `lightning-datatable`.   |
| `DYT_INF_Format__c`             |          No | Código ISO 4217 o JSON con `typeAttributes`. |
| `DYT_INF_IsHyperlink__c`        |          Sí | Convierte el valor en enlace al registro.    |

Ejemplo de una columna monetaria:

```xml
<CustomMetadata
  xmlns="http://soap.sforce.com/2006/04/metadata"
  xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
  xmlns:xsd="http://www.w3.org/2001/XMLSchema"
>
    <label>Monto</label>
    <protected>false</protected>
    <values>
        <field>DYT_INF_ColumnOrder__c</field>
        <value xsi:type="xsd:double">2.0</value>
    </values>
    <values>
        <field>DYT_INF_DataType__c</field>
        <value xsi:type="xsd:string">currency</value>
    </values>
    <values>
        <field>DYT_INF_FieldApiName__c</field>
        <value xsi:type="xsd:string">Amount</value>
    </values>
    <values>
        <field>DYT_INF_Format__c</field>
        <value xsi:type="xsd:string">
          {"currencyCode":"USD","currencyDisplayAs":"symbol","step":"0.01"}
        </value>
    </values>
    <values>
        <field>DYT_INF_IsHyperlink__c</field>
        <value xsi:type="xsd:boolean">false</value>
    </values>
    <values>
        <field>DYT_INF_Label__c</field>
        <value xsi:type="xsd:string">Monto</value>
    </values>
    <values>
        <field>DYT_INF_TableConfiguration__c</field>
        <value xsi:type="xsd:string">Sample_Oportunidades</value>
    </values>
</CustomMetadata>
```

### 3. Configurar permisos

El usuario que abre la tabla debe tener acceso a:

- El tipo de metadata.
- El objeto configurado.
- Todos los campos configurados.
- El campo de relación usado en el filtro.
- Los permisos de edición para los campos editables.

Los controles se aplican con `WITH USER_MODE`, `AccessLevel.USER_MODE` y
validaciones de esquema.

### 4. Agregar el componente

En una página de registro:

1. Abre Lightning App Builder.
2. Edita la página de registro.
3. Arrastra `dytPreDynamicTable`.
4. Configura `configName` con el `DeveloperName`, por ejemplo `Sample_Oportunidades`.
5. Guarda y activa la página.

El `recordId` se obtiene automáticamente en una Record Page.

## Crear una tabla por Apex

Usa este modo cuando necesites filtros, joins, agregaciones, lógica de negocio
o una fuente que no sea una consulta directa de un objeto.

### 1. Crear la clase provider

La clase debe implementar `DYT_APP_DynamicTableProvider` y devolver el contrato
esperado por el LWC.

```apex
public with sharing class DYT_APP_OpportunityProvider implements DYT_APP_DynamicTableProvider {
  public Map<String, Object> getTableData(
    Id parentId,
    Integer pageSize,
    Integer pageNumber
  ) {
    Integer offset = (pageNumber - 1) * pageSize;

    List<SObject> records = Database.query(
      'SELECT Id, Name, Amount, CloseDate, Probability ' +
        'FROM Opportunity ' +
        'WHERE AccountId = :parentId ' +
        'ORDER BY CloseDate DESC ' +
        'LIMIT :pageSize OFFSET :offset',
      AccessLevel.USER_MODE
    );

    List<Map<String, Object>> columns = new List<Map<String, Object>>{
      new Map<String, Object>{
        'DYT_INF_Label__c' => 'Oportunidad',
        'DYT_INF_FieldApiName__c' => 'Name',
        'DYT_INF_DataType__c' => 'text',
        'DYT_INF_IsHyperlink__c' => true
      },
      new Map<String, Object>{
        'DYT_INF_Label__c' => 'Monto',
        'DYT_INF_FieldApiName__c' => 'Amount',
        'DYT_INF_DataType__c' => 'currency',
        'DYT_INF_Format__c' => '{"currencyCode":"USD","currencyDisplayAs":"symbol","step":"0.01"}',
        'DYT_INF_IsHyperlink__c' => false
      },
      new Map<String, Object>{
        'DYT_INF_Label__c' => 'Probabilidad',
        'DYT_INF_FieldApiName__c' => 'Probability',
        'DYT_INF_DataType__c' => 'percent',
        'DYT_INF_Format__c' => '{"minimumFractionDigits":0,"maximumFractionDigits":1}',
        'DYT_INF_IsHyperlink__c' => false
      }
    };

    return new Map<String, Object>{
      'orgDomain' => System.URL.getOrgDomainUrl().toExternalForm(),
      'titleTable' => 'Oportunidades',
      'iconTable' => 'standard:opportunity',
      'pageSize' => pageSize,
      'columns' => columns,
      'records' => records
    };
  }
}
```

### 2. Crear la configuración

En `DYT_INF_TableConfiguration`:

| Campo                          | Valor                         |
| ------------------------------ | ----------------------------- |
| `DYT_INF_ExecutionMode__c`     | `ApexClass`                   |
| `DYT_INF_ApexClassName__c`     | `DYT_APP_OpportunityProvider` |
| `DYT_INF_PageSize__c`          | `10`                          |
| `DYT_INF_ObjectApiName__c`     | Puede quedar vacío            |
| `DYT_INF_RelationshipField__c` | Puede quedar vacío            |

Ejemplo:

```xml
<values>
    <field>DYT_INF_ExecutionMode__c</field>
    <value xsi:type="xsd:string">ApexClass</value>
</values>
<values>
    <field>DYT_INF_ApexClassName__c</field>
    <value xsi:type="xsd:string">DYT_APP_OpportunityProvider</value>
</values>
<values>
    <field>DYT_INF_PageSize__c</field>
    <value xsi:type="xsd:double">10.0</value>
</values>
```

### 3. Consideraciones del provider

- La clase se instancia con `Type.forName`.
- Debe implementar el contrato exacto.
- Debe retornar todas las claves esperadas por el LWC.
- El provider debe manejar sus propios permisos y reglas de negocio.
- El modo provider es de lectura en la implementación actual.
- La actualización desde el LWC solo está habilitada para configuraciones
  `Metadata`.

## Formatos de columnas

`DYT_INF_Format__c` acepta:

1. Un código ISO 4217 de tres letras para moneda, por ejemplo `USD`.
2. Un objeto JSON con `typeAttributes` compatibles.

### Currency

```json
{
  "currencyCode": "USD",
  "currencyDisplayAs": "symbol",
  "step": "0.01"
}
```

### Date

```json
{
  "year": "numeric",
  "month": "short",
  "day": "2-digit"
}
```

### Date con hora

```json
{
  "year": "numeric",
  "month": "2-digit",
  "day": "2-digit",
  "hour": "2-digit",
  "minute": "2-digit",
  "hour12": false
}
```

### Number

```json
{
  "minimumFractionDigits": 2,
  "maximumFractionDigits": 2,
  "useGrouping": true
}
```

### Percent

```json
{
  "minimumFractionDigits": 0,
  "maximumFractionDigits": 1
}
```

El LWC convierte automáticamente valores Salesforce de porcentaje de `90` a
`0.9`, porque `lightning-datatable` muestra el formato porcentual usando una
fracción.

### URL

```json
{
  "target": "_blank",
  "tooltip": "Abrir sitio"
}
```

### Location

```json
{
  "latitude": "Latitude__c",
  "longitude": "Longitude__c"
}
```

Los atributos desconocidos se ignoran. Un JSON inválido no rompe la tabla; se
registra en consola y se usa el formato predeterminado del tipo.

## Agregar el componente

### Lightning Record Page

```html
<c-dyt-pre-dynamic-table
  config-name="Sample_Oportunidades"
  record-id="{recordId}"
></c-dyt-pre-dynamic-table>
```

### Otro LWC

```html
<template>
  <c-dyt-pre-dynamic-table
    config-name="Sample_Oportunidades"
    record-id="{recordId}"
  ></c-dyt-pre-dynamic-table>
</template>
```

### Aura

```xml
<c:dytPreDynamicTable
  configName="Sample_Oportunidades"
  recordId="{!v.recordId}"
/>
```

### Flow Screen

1. Crea o edita un Flow Screen.
2. Añade `dytPreDynamicTable`.
3. Configura `configName`.
4. Configura `recordId` con el Id del registro padre.
5. Activa el Flow.

### Experience Cloud

1. Abre Experience Builder.
2. Arrastra `dytPreDynamicTable`.
3. Configura `configName` y `recordId`.
4. Publica el sitio.

## Lightning Out y Visualforce

El proyecto incluye `dytPreLightningOutApp`.

Ejemplo de Visualforce:

```xml
<apex:page standardController="Account">
    <apex:includeLightning />

    <div id="dynamicTableContainer" />

    <script>
        $Lightning.use("c:dytPreLightningOutApp", function () {
            $Lightning.createComponent(
                "c:dytPreDynamicTable",
                {
                    configName: "Sample_Oportunidades",
                    recordId: "{!Account.Id}"
                },
                "dynamicTableContainer",
                function () {}
            );
        });
    </script>
</apex:page>
```

La aplicación Aura debe estar disponible en Lightning Out y el usuario debe
tener acceso al componente, Apex y metadata.

## Seguridad y limitaciones

- Las consultas dinámicas usan `USER_MODE`.
- Los objetos y campos se validan contra el esquema.
- El guardado acepta únicamente objetos y campos definidos por la
  configuración.
- El modo provider no admite edición desde el componente.
- Los formatos JSON son una lista blanca; no se permiten propiedades
  arbitrarias.
- Las consultas dinámicas deben usar API names válidos.
- Los usuarios necesitan permisos CRUD/FLS para ver o editar datos.
- Los registros Custom Metadata deben desplegarse antes de usar la tabla.

## Validación

Ejecuta lint:

```bash
npm run lint
```

Ejecuta pruebas LWC:

```bash
npm run test:unit
```

Ejecuta validación Apex con dry-run:

```bash
sf project deploy start \
  --target-org MiOrg \
  --manifest manifest/package.xml \
  --dry-run \
  --test-level RunSpecifiedTests \
  --tests DYT_APP_DynamicTableTest \
  --tests DYT_DAT_DynamicTableDataSaverTest \
  --tests DYT_DAT_DynamicTableSelectorTest
```

## Solución de problemas

### La tabla no muestra datos

- Confirma que `configName` coincide con el `DeveloperName`.
- Confirma que `recordId` representa el padre esperado.
- Verifica el campo `DYT_INF_RelationshipField__c`.
- Revisa CRUD/FLS del usuario.
- Confirma que existen registros relacionados.

### El campo no existe

- Usa el API Name exacto, incluyendo sufijos como `__c`.
- Confirma que el campo pertenece al objeto configurado.

### El formato no se aplica

- Confirma que `DYT_INF_DataType__c` coincide con el formato.
- Usa JSON válido.
- Usa solamente atributos admitidos para ese tipo.
- Para moneda, `USD` sigue siendo compatible como formato simple.

### El provider no se ejecuta

- Confirma que `DYT_INF_ExecutionMode__c` sea `ApexClass`.
- Confirma que `DYT_INF_ApexClassName__c` contiene el nombre exacto.
- La clase debe implementar `DYT_APP_DynamicTableProvider`.
- La clase debe retornar las claves esperadas por el LWC.

### El despliegue falla por propiedades requeridas

- App Page y Home Page usan propiedades opcionales.
- Flow Screen y Experience Cloud requieren `configName` y `recordId`.
- Record Page requiere `configName`; `recordId` se obtiene automáticamente.

## Referencias

- [Salesforce LWC Recipes](https://github.com/trailheadapps/lwc-recipes):
  ejemplos oficiales de `lightning-datatable`, edición inline y pruebas.
- [Dynamic Reusable Data Table for Salesforce LWC](https://github.com/kiransreeramprathi/salesforce-dynamic-datatable-lwc):
  referencia secundaria para arquitectura de datatable dinámico; este proyecto
  mantiene su propio contrato, seguridad y formato.
- [Salesforce LWC Documentation](https://developer.salesforce.com/docs/platform/lwc/guide)
- [Lightning Datatable Documentation](https://developer.salesforce.com/docs/platform/lwc/guide/data-table.html)
- [Custom Metadata Types](https://developer.salesforce.com/docs/atlas.en-us.api_meta.meta/api_meta/meta_custommetadata.htm)
- [Lightning Out](https://developer.salesforce.com/docs/platform/lwc/guide/lightning-out.html)
