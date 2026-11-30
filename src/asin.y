/*****************************************************************************/
/**  Ejemplo de BISON-I: S E M - 2          jbenedi@dsic.upv.es>     V. 24  **/
/*****************************************************************************/
%{
#include <string.h>
#include "header.h"
#include "libtds.h"

static int dvarGlobal;
%}

%union {
    char *ident;   /* Nombre del identificador */
    int cent;      /* Valor de la constante numerica entera */
    struct{
        int ref;   /*Referencia al dominio*/
        int num;   /*Numero de parametros*/
    } param;
}

%token MAS_ MENOS_ POR_ DIV_
%token <cent> CTE_ 

%token ASIG_ NOT_ IGUAL_ DESIGUAL_ AND_ OR_
%token MAYOR_ MENOR_ MAYOR_IGUAL_ MENOR_IGUAL_
%token AP_ CP_ AC_ CC_ AL_ CL_ PCOMA_ COMA_
%token TRUE_ FALSE_ INT_ BOOL_ RETURN_ PRINT_
%token IF_ ELSE_ FOR_ SWITCH_
%token LESS_ EQUAL_ GREATER_ READ_ 
%token <ident> ID_

%type <cent> tipoSimp
%type <cent> const
%type <cent> paramForm
%type <param> listParamForm
%type <cent> paramAct
%type <cent> listParamAct
%type <cent> expre
%type <cent> expreLogic
%type <cent> expreIgual
%type <cent> expreRel
%type <cent> expreAd
%type <cent> expreMul
%type <cent> expreUna
%type <cent> expreSufi
%type <cent> opUna

%%

programa :
    {
        niv = 0;
        dvar = 0;
        cargaContexto(niv);
    }
    listDecla
    {
        SIMB sim = obtTdS("main");
        if ((sim.t != T_ENTERO && sim.t != T_LOGICO) || sim.ref < 0)
            yyerror("El programa no tiene main");

        if (verTdS)
            mostrarTdS();
    }
    ;

listDecla : decla
          | listDecla decla
          ;

decla : declaVar
      | declaFunc
      ;

declaVar : tipoSimp ID_ PCOMA_
         {
             if (!insTdS($2, VARIABLE, $1, niv, dvar, -1))
                 yyerror("Identificador repetido");
             else
                 dvar += TALLA_TIPO_SIMPLE;
         }
         | tipoSimp ID_ ASIG_ const PCOMA_
              {
                  if ($1 != $4)
                      yyerror("Error de tipos en la inicializacion");

                  if (!insTdS($2, VARIABLE, $1, niv, dvar, -1))
                      yyerror("Identificador repetido");
                  else
                      dvar += TALLA_TIPO_SIMPLE;
              }
         | tipoSimp ID_ AC_ CTE_ CC_ PCOMA_
              {
                  int numelem = $4;
                  if ($4 <= 0) {
                      yyerror("El tamaño del vector debe ser positivo");
                      numelem = 0;   /* se inserta igualmente para evitar errores en cascada */
                  }

                  int ref = insTdA($1, numelem);

                  if (!insTdS($2, VARIABLE, T_ARRAY, niv, dvar, ref))
                      yyerror("Identificador repetido");
                  else
                      dvar += numelem * TALLA_TIPO_SIMPLE;
              }
         ;

const : CTE_   { $$ = T_ENTERO; }
      | TRUE_  { $$ = T_LOGICO; }
      | FALSE_ { $$ = T_LOGICO; }
      ;

tipoSimp : INT_   { $$ = T_ENTERO; }
         | BOOL_  { $$ = T_LOGICO; }
         ;

declaFunc : tipoSimp ID_
            {
                dvarGlobal = dvar;
                niv = 1;
                dvar = 0;
                cargaContexto(niv);
            }
            AP_ paramForm CP_
            {
                /* La funcion se guarda en el nivel global (0) con su dominio ($5) */
                if (!insTdS($2, FUNCION, $1, 0, 0, $5))
                    yyerror("Identificador repetido");
            }
            AL_ declaVarLocal listInst RETURN_ expre PCOMA_
            {
                /* Tras el ';' del return, para que el error salga en su linea.
                   obtTdD(-1) da la funcion actual; T_ERROR si no se pudo insertar */
                INF inf = obtTdD(-1);
                if (inf.tipo == T_ERROR)
                    yyerror("En la declaracion de la funcion");
                else if ($12 != T_ERROR && $12 != inf.tipo)   /* $12 es la expresion del return */
                    yyerror("Error de tipos en el return");
            }
            CL_
            {
                /* Si un main no se pudo insertar es porque ya habia otro */
                if (strcmp($2, "main") == 0 && obtTdD(-1).tipo == T_ERROR)
                    yyerror("El programa tiene mas de un main");

                if (verTdS)
                    mostrarTdS();

                descargaContexto(niv);
                niv = 0;
                dvar = dvarGlobal;
            }
          ;

paramForm : /* vacío */
          {
            $$ = insTdD(-1, T_VACIO);
          }
          | listParamForm
          {
            $$ = $1.ref;
          }
          ;

listParamForm : tipoSimp ID_
              {
                  $$.ref = insTdD(-1, $1);
                  $$.num = 1;

                  if (!insTdS($2, PARAMETRO, $1, niv,
                              -TALLA_SEGENLACES - 1, -1))
                      yyerror("Identificador repetido");
              }
              | tipoSimp ID_ COMA_ listParamForm
              {
                  $$.ref = insTdD($4.ref, $1);
                  $$.num = $4.num + 1;

                  if (!insTdS($2, PARAMETRO, $1, niv,
                              -TALLA_SEGENLACES - $$.num * TALLA_TIPO_SIMPLE, -1))
                      yyerror("Identificador repetido");
              }
              ;


declaVarLocal : /* vacío */
              | declaVarLocal declaVar
              ;

listInst : /* vacío */
         | listInst inst
         ;

inst : AL_ listInst CL_
     | instExpre
     | instEntSal
     | instSelec
     | instIter
     | instSwitch
     ;

instSwitch : SWITCH_ ID_
             {
                 SIMB sim = obtTdS($2);
                 if (sim.t == T_ERROR)
                     yyerror("Identificador no declarado");
                 else if (sim.t != T_ENTERO || sim.ref != -1)
                     yyerror("La variable del switch debe ser entera");
             }
             AL_ Less Equal Greater CL_
           ;

Less : LESS_ inst
     ;

Equal : EQUAL_ inst
      ;

Greater : GREATER_ inst
        ;

instExpre : expre PCOMA_
          | PCOMA_
          ;

instEntSal : READ_ AP_ ID_ CP_ PCOMA_
             {
                 SIMB sim = obtTdS($3);
                 if (sim.t == T_ERROR)
                     yyerror("Identificador no declarado");
                 else if (sim.t != T_ENTERO || sim.ref != -1)
                     yyerror("El argumento del read debe ser entero");
             }
           | PRINT_ AP_ expre CP_ PCOMA_
             {
                 if ($3 != T_ERROR && $3 != T_ENTERO)
                     yyerror("La expresion del print debe ser entera");
             }
           ;

/* La comprobacion se hace tras el ')' para que el error salga en la linea del if */
instSelec : IF_ AP_ expre CP_
            {
                if ($3 != T_ERROR && $3 != T_LOGICO)
                    yyerror("La expresion del if debe ser logica");
            }
            inst ELSE_ inst
          ;

instIter : FOR_ AP_ expreOP PCOMA_ expre PCOMA_ expreOP CP_
           {
               if ($5 != T_ERROR && $5 != T_LOGICO)
                   yyerror("La expresion del for debe ser logica");
           }
           inst
         ;

expreOP : /* vacío */
        | expre
        ;

expre : expreLogic
      | ID_ ASIG_ expre
        {
            SIMB sim = obtTdS($1);
            $$ = T_ERROR;
            if (sim.t == T_ERROR) {
                yyerror("Identificador no declarado");
            } else if ($3 != T_ERROR) { /* si $3 es T_ERROR el error ya se dio */
                if ((sim.t != T_ENTERO && sim.t != T_LOGICO) || sim.ref != -1 || sim.t != $3)
                    yyerror("Error de tipos en la asignacion");
                else
                    $$ = sim.t;
            }
        }
      | ID_ AC_ expre CC_ ASIG_ expre
        {
            SIMB sim = obtTdS($1);
            $$ = T_ERROR;
            if (sim.t == T_ERROR) {
                yyerror("Identificador no declarado");
            } else if (sim.t != T_ARRAY) {
                yyerror("El identificador no es un vector");
            } else if ($3 != T_ERROR && $6 != T_ERROR) {
                DIM dim = obtTdA(sim.ref);
                if ($3 != T_ENTERO)
                    yyerror("El indice debe ser de tipo entero");
                else if (dim.telem != $6)
                    yyerror("Error de tipos en la asignacion");
                else
                    $$ = dim.telem;
            }
        }
      ;

expreLogic : expreIgual
           | expreLogic opLogic expreIgual
             {
                 $$ = T_ERROR;
                 if ($1 != T_ERROR && $3 != T_ERROR) {
                     if ($1 == T_LOGICO && $3 == T_LOGICO)
                         $$ = T_LOGICO;
                     else
                         yyerror("Error de tipos en la expresion logica");
                 }
             }
           ;

expreIgual : expreRel
           | expreIgual opIgual expreRel
             {
                 $$ = T_ERROR;
                 if ($1 != T_ERROR && $3 != T_ERROR) {
                     if ($1 == $3)
                         $$ = T_LOGICO;
                     else
                         yyerror("Error de tipos en la expresion de igualdad");
                 }
             }
           ;

expreRel : expreAd
         | expreRel opRel expreAd
           {
               $$ = T_ERROR;
               if ($1 != T_ERROR && $3 != T_ERROR) {
                   if ($1 == T_ENTERO && $3 == T_ENTERO)
                       $$ = T_LOGICO;
                   else
                       yyerror("Error de tipos en la expresion relacional");
               }
           }
         ;

expreAd : expreMul
        | expreAd opAd expreMul
          {
              $$ = T_ERROR;
              if ($1 != T_ERROR && $3 != T_ERROR) {
                  if ($1 == T_ENTERO && $3 == T_ENTERO)
                      $$ = T_ENTERO;
                  else
                      yyerror("Error de tipos en la expresion aditiva");
              }
          }
        ;

expreMul : expreUna
         | expreMul opMul expreUna
           {
               $$ = T_ERROR;
               if ($1 != T_ERROR && $3 != T_ERROR) {
                   if ($1 == T_ENTERO && $3 == T_ENTERO)
                       $$ = T_ENTERO;
                   else
                       yyerror("Error de tipos en la expresion multiplicativa");
               }
           }
         ;

expreUna : expreSufi
         | opUna expreUna
           {
               $$ = T_ERROR;
               if ($2 != T_ERROR) {
                   if ($1 == NOT_ && $2 == T_LOGICO)        /* !  necesita logico */
                       $$ = T_LOGICO;
                   else if ($1 != NOT_ && $2 == T_ENTERO)   /* + - necesitan entero */
                       $$ = T_ENTERO;
                   else
                       yyerror("Error de tipos en la expresion unaria");
               }
           }
         ;

expreSufi : const { $$ = $1; }
          | AP_ expre CP_ {$$ = $2; }
          | ID_
            {
              SIMB sim = obtTdS($1);
              if (sim.t == T_ERROR){
                yyerror("Identificador no declarado");
                $$ = T_ERROR;
              }
              else if ((sim.t != T_ENTERO && sim.t != T_LOGICO) || sim.ref != -1){
                yyerror("Identificador no valido como expresion simple ");
                $$ = T_ERROR;
              } else {
                $$ = sim.t;
              }
            }
          | ID_ AC_ expre CC_
            {
                SIMB sim = obtTdS($1);
                if (sim.t == T_ERROR){
                    yyerror("Identificador no declarado");
                    $$ = T_ERROR;
                } else if (sim.t != T_ARRAY){
                    yyerror("El identificador no es un vector");
                    $$ = T_ERROR;
                } else if ($3 == T_ERROR){ /* el error ya se dio en el indice */
                    $$ = T_ERROR;
                } else if ($3 != T_ENTERO) {
                    yyerror("El indice debe ser de tipo entero");
                    $$ = T_ERROR;
                } else {
                    DIM dim = obtTdA(sim.ref);
                    $$ = dim.telem;
                }
            }
          | ID_ AP_ paramAct CP_
            {
                SIMB sim = obtTdS($1);
                if (sim.t == T_ERROR){
                    yyerror("Funcion no declarada");
                    $$ = T_ERROR;
                } else if ((sim.t != T_ENTERO && sim.t != T_LOGICO) || sim.ref < 0){
                    yyerror("El identificador no es una funcion");
                    $$ = T_ERROR;
                } else if ($3 == -1){ /*en listParamAct hemos declarado que devuelve -1 si algún argumento tiene T_ERROR*/
                    $$ = T_ERROR;
                } else if (!cmpDom(sim.ref, $3)){ /*Comparar el dominio declarado con el de la llamada*/
                    yyerror("Los argumentos no coinciden con los parametros de la funcion");
                    $$ = T_ERROR;
                } else {
                    $$ = sim.t;
                }
            }
          ;

paramAct : /* vacío */
            {
                $$ = insTdD(-1, T_VACIO);
            }
         | listParamAct
            {
                $$ = $1;
            }
         ;

listParamAct : expre
                {
                    if ($1 == T_ERROR){
                        $$ = -1;
                    } else {
                        $$ = insTdD(-1, $1);
                    }
                }
             | expre COMA_ listParamAct
                {
                    if ($1 == T_ERROR || $3 == -1){
                        $$ = -1;
                    } else {
                        $$ = insTdD($3, $1);
                    }
                }
             ;

opLogic : AND_
        | OR_
        ;

opIgual : IGUAL_
        | DESIGUAL_
        ;

opRel : MAYOR_
      | MENOR_
      | MAYOR_IGUAL_
      | MENOR_IGUAL_
      ;

opAd : MAS_
     | MENOS_
     ;

opMul : POR_
      | DIV_
      ;

opUna : MAS_   { $$ = MAS_; }
      | MENOS_ { $$ = MENOS_; }
      | NOT_   { $$ = NOT_; }
      ;

%%
