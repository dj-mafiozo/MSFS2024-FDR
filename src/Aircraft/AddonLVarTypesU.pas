{$StackFrames On}
/// <summary>
/// Definicje podstawowych typów rekordowych opisujących zmienne L:Var oraz profile dodatkowych statków powietrznych.
/// </summary>
/// <remarks>
/// Jednostka współdzielona przez katalogi L:Var poszczególnych dodatków oraz główny agregator
/// <see cref="AddonLVarCatalogU"/>.
/// </remarks>
Unit AddonLVarTypesU;

Interface

 Type
  /// <summary>
  /// Opis pojedynczego pola zmiennej L:Var przypisanego do konkretnego dostawcy dodatku.
  /// </summary>
  /// <seealso cref="TAddonLVarProfile"/>
  TAddonLVarField = Record
   /// <summary>
   /// Identyfikator dostawcy (profilu dodatku), np. <c>PMDGDC6</c> lub <c>TFDiMD11</c>.
   /// </summary>
   Provider : String;
   /// <summary>
   /// Nazwa zmiennej L:Var w symulatorze MSFS.
   /// </summary>
   Name : String;
   /// <summary>
   /// Jednostka źródłowa przekazywana do SimConnect przy odczycie zmiennej (np. <c>number</c>, <c>bool</c>).
   /// </summary>
   SourceUnits : String;
   /// <summary>
   /// Etykieta lub sposób formatowania wartości prezentowanej użytkownikowi.
   /// </summary>
   DisplayValue : String;
  End;

/// <summary>
/// Metadane profilu dodatkowego statku powietrznego w zbiorczym katalogu zmiennych L:Var.
/// </summary>
/// <remarks>
/// Pola <see cref="First"/> oraz <see cref="Count"/> wyznaczają ciągły wycinek tablicy
/// <c>AddonFields</c> w jednostce <see cref="AddonLVarCatalogU"/>.
/// </remarks>
/// <seealso cref="TAddonLVarField"/>

  TAddonLVarProfile = Record
   /// <summary>
   /// Krótki identyfikator dostawcy profilu, spójny z polem <see cref="TAddonLVarField.Provider"/>.
   /// </summary>
   Provider : String;
   /// <summary>
   /// Czytelna nazwa statku powietrznego prezentowana w interfejsie użytkownika.
   /// </summary>
   Title : String;
   /// <summary>
   /// Indeks pierwszego pola L:Var tego profilu w zbiorczej tablicy <c>AddonFields</c>.
   /// </summary>
   First : Integer;
   /// <summary>
   /// Liczba pól L:Var przypisanych do profilu.
   /// </summary>
   Count : Integer;
  End;

/// <summary>
/// Powiązanie dokładnego tytułu malowania lub wariantu samolotu z indeksem profilu dodatku.
/// </summary>
/// <seealso cref="TAddonLVarProfile"/>

  TAddonTitle = Record
   /// <summary>
   /// Indeks profilu w tablicy <c>AddonProfiles</c> (od zera).
   /// </summary>
   Profile : Integer;
   /// <summary>
   /// Dokładny tytuł statku powietrznego zgłaszany przez symulator (wartość <c>TITLE</c>).
   /// </summary>
   Title : String;
  End;

Implementation

End.
