/* ============================================================================
   File: 09-03-create-ev-population-agent.sql

   Purpose:
   Create a Cortex Agent object in Snowsight and configure it to use the EV
   Population semantic view through Cortex Analyst.

   Scope:
   Prepare the agent metadata, response/orchestration instructions, suggested
   questions, semantic-view tool, and warehouse execution environment. This
   script does not run a prompt or claim that trial-account AI access works.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-07
   Created by: Marco Norbiato

   Prerequisites:
   - 09-00-create-ev-population-semantic-view.sql has completed.
   - EV_CARS.ANALYTICS and WH_HIRE_ME_SNOW exist.
   - The execution role has CREATE AGENT on EV_CARS.ANALYTICS, required
     database/schema usage, warehouse usage, and SELECT on the semantic view.

   Execution order: 09-03 after 09-00 through 09-02
   ============================================================================ */

CREATE OR REPLACE AGENT EV_CARS.ANALYTICS.AGT_EV_POPULATION_INTELLIGENCE
  COMMENT = 'Read-only EV Population business analyst over the governed Gold semantic view'
  PROFILE = '{"display_name": "EV Population Intelligence"}'
  FROM SPECIFICATION
  $$
  models:
    orchestration: auto

  instructions:
    response: "Answer in the language used by the question. Be concise, state relevant metrics and filters, and include material data caveats. Do not claim causality or invent values."
    orchestration: "For questions about EV Population counts, geography, vehicle types, electric range, MSRP, or CAFV classification, use EV_Population_Analyst. Do not use general model knowledge to provide dataset values."
    sample_questions:
      - question: "Quantos veículos válidos estão representados no conjunto atual?"
      - question: "Quantos veículos observados são BEV e quantos são PHEV?"
      - question: "Quais estados têm mais veículos observados?"
      - question: "Qual é o alcance elétrico médio positivo por tipo de veículo?"
      - question: "Qual é o MSRP base médio positivo por fabricante e ano do modelo?"
      - question: "How are observed vehicles distributed by CAFV classification in each state?"

  tools:
    - tool_spec:
        type: "cortex_analyst_text_to_sql"
        name: "EV_Population_Analyst"
        description: "Answers governed business questions about the observed EV Population using Gold dimensions and metrics."

  tool_resources:
    EV_Population_Analyst:
      semantic_view: "EV_CARS.GOLD.SV_EV_POPULATION_INTELLIGENCE"
      execution_environment:
        type: "warehouse"
        warehouse: "WH_HIRE_ME_SNOW"
        query_timeout: 60
  $$;
