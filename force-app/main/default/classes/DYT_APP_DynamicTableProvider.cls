/**
 * @description       : Interfaz que define el contrato para extender las funcionalides del componente Dynamic Table mediante lógica personalizada
 * @author            : Angel Fuertes Gomez
 * @group             : DYT
 * @last modified on  : 11-12-2025
 * @last modified by  : Angel Fuertes Gomez
 **/
public interface DYT_APP_DynamicTableProvider {
  Map<String, Object> getTableData(
    Id parentId,
    Integer pageSize,
    Integer pageNumber
  );
}
