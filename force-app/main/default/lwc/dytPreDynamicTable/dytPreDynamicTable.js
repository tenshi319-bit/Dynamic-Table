import { LightningElement, api, wire } from "lwc";
import getTableData from "@salesforce/apex/DYT_APP_DynamicTable.getTableData";
import updateRecords from "@salesforce/apex/DYT_DAT_DynamicTableDataSaver.updateRecords";
import { refreshApex } from "@salesforce/apex";
import { ShowToastEvent } from "lightning/platformShowToastEvent";

const DEFAULT_TITLE = "...";
const DEFAULT_ICON = "custom:custom63";
const NUMERIC_PATTERN = /^-?\d+([.,]\d+)?$|^-?\d{1,3}([.,]\d{3})*([.,]\d+)?$/;
const FORMAT_ATTRIBUTES = {
  currency: ["currencyCode", "currencyDisplayAs", "step"],
  date: [
    "year",
    "month",
    "day",
    "hour",
    "minute",
    "second",
    "hour12",
    "timeZone",
    "timeZoneName"
  ],
  "date-local": [
    "year",
    "month",
    "day",
    "hour",
    "minute",
    "second",
    "hour12",
    "timeZone",
    "timeZoneName"
  ],
  number: [
    "minimumIntegerDigits",
    "minimumFractionDigits",
    "maximumFractionDigits",
    "minimumSignificantDigits",
    "maximumSignificantDigits",
    "useGrouping"
  ],
  percent: [
    "minimumIntegerDigits",
    "minimumFractionDigits",
    "maximumFractionDigits",
    "minimumSignificantDigits",
    "maximumSignificantDigits",
    "useGrouping"
  ],
  url: ["target", "tooltip"],
  location: ["latitude", "longitude"]
};

export default class DytPreDynamicTable extends LightningElement {
  @api configName;
  @api recordId;

  pageNumber = 1;
  columns = [];
  records = [];
  draftValues = [];
  titleTable = DEFAULT_TITLE;
  iconTable = DEFAULT_ICON;
  pageSize = 0;
  isLoading = true;
  isSaving = false;
  errorMessage = "";
  wiredResult;

  @wire(getTableData, {
    configName: "$configName",
    parentId: "$recordId",
    pageNumber: "$pageNumber"
  })
  handleTableData(result) {
    this.wiredResult = result;
    this.isLoading = result.loading === true || (!result.data && !result.error);

    if (result.error) {
      this.handleLoadError(result.error);
      return;
    }

    if (!result.data) {
      return;
    }

    this.applyTableData(result.data);
  }

  get hasRecords() {
    return this.records.length > 0;
  }

  get hasDrafts() {
    return this.draftValues.length > 0;
  }

  get hasError() {
    return Boolean(this.errorMessage);
  }

  get recordCountLabel() {
    const count = this.records.length;
    return `${count} ${count === 1 ? "registro" : "registros"} en esta página`;
  }

  get canGoPrevious() {
    return this.pageNumber > 1 && !this.isLoading && !this.isSaving;
  }

  get canGoNext() {
    return (
      this.pageSize > 0 &&
      this.records.length === this.pageSize &&
      !this.isLoading &&
      !this.isSaving
    );
  }

  get isPreviousDisabled() {
    return !this.canGoPrevious;
  }

  get isNextDisabled() {
    return !this.canGoNext;
  }

  get formattedColumns() {
    return this.columns
      .filter((column) => {
        const fieldApiName = column?.DYT_INF_FieldApiName__c?.trim();
        return fieldApiName?.toLowerCase() !== "id";
      })
      .map((column) => {
        const typeAttributes = this.getTypeAttributes(column);
        if (column.DYT_INF_IsHyperlink__c) {
          return {
            label: column.DYT_INF_Label__c,
            fieldName: "recordLink",
            type: "url",
            typeAttributes: {
              label: { fieldName: column.DYT_INF_FieldApiName__c },
              ...typeAttributes,
              target: typeAttributes.target ?? "_blank"
            }
          };
        }

        return {
          label: column.DYT_INF_Label__c,
          fieldName: column.DYT_INF_FieldApiName__c,
          type: column.DYT_INF_DataType__c,
          editable:
            column.DYT_INF_DataType__c !== "percent" &&
            Boolean(column.DYT_INF_IsEditable__c),
          typeAttributes
        };
      });
  }

  getTypeAttributes(column) {
    const dataType = column.DYT_INF_DataType__c;
    const allowedAttributes = FORMAT_ATTRIBUTES[dataType];
    if (!allowedAttributes) {
      return {};
    }

    const format = column.DYT_INF_Format__c?.trim();
    if (!format) {
      return dataType === "currency"
        ? { currencyDisplayAs: "symbol", step: "0.01" }
        : {};
    }

    if (dataType === "currency" && /^[A-Za-z]{3}$/.test(format)) {
      return {
        currencyCode: format.toUpperCase(),
        currencyDisplayAs: "symbol",
        step: "0.01"
      };
    }

    try {
      const parsedFormat = JSON.parse(format);
      if (
        parsedFormat === null ||
        Array.isArray(parsedFormat) ||
        typeof parsedFormat !== "object"
      ) {
        throw new TypeError("El formato debe ser un objeto JSON.");
      }

      const typeAttributes = {};
      allowedAttributes.forEach((attributeName) => {
        if (Object.hasOwn(parsedFormat, attributeName)) {
          typeAttributes[attributeName] = parsedFormat[attributeName];
        }
      });

      if (dataType === "currency") {
        return {
          currencyDisplayAs: "symbol",
          step: "0.01",
          ...typeAttributes
        };
      }
      return typeAttributes;
    } catch (error) {
      console.error(
        `Formato inválido para la columna ${column.DYT_INF_Label__c ?? ""}: ${error.message}`
      );
      return dataType === "currency"
        ? { currencyDisplayAs: "symbol", step: "0.01" }
        : {};
    }
  }

  applyTableData(data) {
    this.errorMessage = "";
    this.titleTable = data.titleTable ?? DEFAULT_TITLE;
    this.iconTable = data.iconTable ?? DEFAULT_ICON;
    this.pageSize = Number(data.pageSize) || 0;
    this.columns = Array.isArray(data.columns) ? data.columns : [];

    const orgDomain = data.orgDomain ?? "";
    const percentFields = new Set(
      this.columns
        .filter((column) => column.DYT_INF_DataType__c === "percent")
        .map((column) => column.DYT_INF_FieldApiName__c)
    );
    this.records = Array.isArray(data.records)
      ? data.records.map((record) => {
          const formattedRecord = {
            ...record,
            recordLink:
              orgDomain && record?.Id ? `${orgDomain}/${record.Id}` : undefined
          };
          percentFields.forEach((fieldName) => {
            if (typeof formattedRecord[fieldName] === "number") {
              formattedRecord[fieldName] /= 100;
            }
          });
          return formattedRecord;
        })
      : [];
  }

  handleLoadError(error) {
    this.errorMessage = this.getErrorMessage(error);
    this.records = [];
    this.columns = [];
    this.draftValues = [];
  }

  handlePrevious() {
    if (!this.canGoPrevious) {
      return;
    }

    this.pageNumber -= 1;
    this.draftValues = [];
  }

  handleNext() {
    if (!this.canGoNext) {
      return;
    }

    this.pageNumber += 1;
    this.draftValues = [];
  }

  handleCellChange(event) {
    const changedValues = event.detail.draftValues ?? [];
    const draftValuesById = new Map(
      this.draftValues.map((draft) => [draft.Id, draft])
    );

    changedValues.forEach((changedValue) => {
      const normalizedDraft = Object.fromEntries(
        Object.entries(changedValue).map(([fieldName, value]) => [
          fieldName,
          fieldName === "Id" ? value : this.normalizeValue(value)
        ])
      );
      draftValuesById.set(normalizedDraft.Id, {
        ...draftValuesById.get(normalizedDraft.Id),
        ...normalizedDraft
      });
    });

    this.draftValues = Array.from(draftValuesById.values());
  }

  normalizeValue(value) {
    if (value === null || value === undefined || typeof value === "number") {
      return value;
    }

    if (typeof value !== "string") {
      return value;
    }

    const rawValue = value.trim();
    if (!NUMERIC_PATTERN.test(rawValue)) {
      return value;
    }

    const normalizedValue = rawValue
      .replace(/\.(?=\d{3}(\D|$))/g, "")
      .replace(",", ".");
    const numericValue = Number(normalizedValue);
    return Number.isNaN(numericValue) ? value : numericValue;
  }

  async handleSave() {
    if (!this.hasDrafts || this.isSaving) {
      return;
    }

    this.isSaving = true;
    try {
      const result = await updateRecords({
        configName: this.configName,
        records: this.draftValues
      });

      if (result.errorCount > 0) {
        this.showUpdateErrors(result.errors);
        return;
      }

      await refreshApex(this.wiredResult);
      this.draftValues = [];
      this.showToast(
        "Éxito",
        "Registros actualizados correctamente",
        "success"
      );
    } catch (error) {
      this.showToast("Error", this.getErrorMessage(error), "error");
    } finally {
      this.isSaving = false;
    }
  }

  showUpdateErrors(errors) {
    const recordsById = new Map(
      this.records.map((record) => [record.Id, record])
    );

    (errors ?? []).forEach((error) => {
      const record = recordsById.get(error?.Id);
      const recordName =
        record?.Name ?? "(Registro sin nombre o no encontrado)";
      const message = error?.Message ?? "Error sin detalle";
      this.showToast("Error", `${recordName} - ${message}`, "error");
    });
  }

  cancelChanges() {
    if (!this.isSaving) {
      this.draftValues = [];
    }
  }

  getErrorMessage(error) {
    if (error?.body?.message) {
      return error.body.message;
    }

    if (Array.isArray(error?.body)) {
      return error.body.map((item) => item.message).join(", ");
    }

    return error?.message ?? "Error desconocido";
  }

  showToast(title, message, variant) {
    this.dispatchEvent(
      new ShowToastEvent({
        title,
        message,
        variant
      })
    );
  }
}
