import { createElement } from "lwc";
import getTableData from "@salesforce/apex/DYT_APP_DynamicTable.getTableData";
import DytPreDynamicTable from "c/dytPreDynamicTable";

jest.mock(
  "@salesforce/apex/DYT_APP_DynamicTable.getTableData",
  () => {
    const { createApexTestWireAdapter } = jest.requireActual(
      "@salesforce/sfdx-lwc-jest"
    );
    return {
      default: createApexTestWireAdapter()
    };
  },
  { virtual: true }
);

const getTableDataAdapter = getTableData;

function flushPromises() {
  return Promise.resolve().then(() => Promise.resolve());
}

function createComponent() {
  const element = createElement("c-dyt-pre-dynamic-table", {
    is: DytPreDynamicTable
  });
  element.configName = "DYT_TestConfiguration";
  element.recordId = "001000000000001";
  document.body.appendChild(element);
  return element;
}

describe("c-dyt-pre-dynamic-table", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("renders loading state before data is available", async () => {
    const element = createComponent();
    await flushPromises();
    expect(getTableDataAdapter.getLastConfig()).toEqual({
      configName: "DYT_TestConfiguration",
      parentId: "001000000000001",
      pageNumber: 1
    });

    const spinner = element.shadowRoot.querySelector("lightning-spinner");
    expect(spinner).not.toBeNull();
  });

  it("renders records and page controls from the wired response", async () => {
    const element = createComponent();
    await flushPromises();
    getTableDataAdapter.emit({
      titleTable: "Contactos",
      iconTable: "standard:contact",
      orgDomain: "https://example.test",
      pageSize: 2,
      columns: [
        {
          DYT_INF_Label__c: "Nombre",
          DYT_INF_FieldApiName__c: "Name",
          DYT_INF_DataType__c: "text",
          DYT_INF_IsEditable__c: true
        },
        {
          DYT_INF_Label__c: "Monto",
          DYT_INF_FieldApiName__c: "Amount",
          DYT_INF_DataType__c: "currency",
          DYT_INF_Format__c: "usd",
          DYT_INF_IsEditable__c: false
        },
        {
          DYT_INF_Label__c: "Fecha",
          DYT_INF_FieldApiName__c: "CreatedDate",
          DYT_INF_DataType__c: "date",
          DYT_INF_Format__c:
            '{"year":"numeric","month":"short","day":"2-digit"}',
          DYT_INF_IsEditable__c: false
        },
        {
          DYT_INF_Label__c: "Porcentaje",
          DYT_INF_FieldApiName__c: "Probability",
          DYT_INF_DataType__c: "percent",
          DYT_INF_Format__c:
            '{"minimumFractionDigits":1,"maximumFractionDigits":2}',
          DYT_INF_IsEditable__c: true
        },
        {
          DYT_INF_Label__c: "Sitio",
          DYT_INF_FieldApiName__c: "Website",
          DYT_INF_DataType__c: "url",
          DYT_INF_Format__c: '{"target":"_blank","tooltip":"Abrir sitio"}',
          DYT_INF_IsEditable__c: false
        }
      ],
      records: [
        {
          Id: "003000000000001",
          Name: "Contacto 1",
          Probability: 90
        },
        { Id: "003000000000002", Name: "Contacto 2" }
      ]
    });

    await flushPromises();

    const table = element.shadowRoot.querySelector("lightning-datatable");
    const tableContainer = table.parentElement;
    const buttons = element.shadowRoot.querySelectorAll("lightning-button");
    expect(table).not.toBeNull();
    expect(tableContainer.classList.contains("slds-box")).toBe(true);
    expect(table.data).toHaveLength(2);
    expect(table.data[0].recordLink).toBe(
      "https://example.test/003000000000001"
    );
    expect(table.columns[1].typeAttributes).toEqual({
      currencyCode: "USD",
      currencyDisplayAs: "symbol",
      step: "0.01"
    });
    expect(table.columns[2].typeAttributes).toEqual({
      year: "numeric",
      month: "short",
      day: "2-digit"
    });
    expect(table.columns[3].typeAttributes).toEqual({
      minimumFractionDigits: 1,
      maximumFractionDigits: 2
    });
    expect(table.columns[3].editable).toBe(false);
    expect(table.data[0].Probability).toBe(0.9);
    expect(table.columns[4].typeAttributes).toEqual({
      target: "_blank",
      tooltip: "Abrir sitio"
    });
    expect(buttons[0].disabled).toBe(true);
    expect(buttons[1].disabled).toBe(false);
    expect(element.shadowRoot.textContent).not.toContain(
      "Sin cambios pendientes"
    );
  });

  it("renders a user-facing error and clears table content", async () => {
    const element = createComponent();
    await flushPromises();
    getTableDataAdapter.emitError({
      body: { message: "No tiene acceso a esta configuración." }
    });

    await flushPromises();

    const alert = element.shadowRoot.querySelector('[role="alert"]');
    expect(alert).not.toBeNull();
    expect(alert.textContent).toContain(
      "No tiene acceso a esta configuración."
    );
    expect(element.shadowRoot.querySelector("lightning-datatable")).toBeNull();
  });
});
