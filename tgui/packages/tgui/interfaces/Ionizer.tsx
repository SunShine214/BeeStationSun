import { useState } from 'react';
import { useBackend } from 'tgui/backend';

import { Button, Flex, Knob, Section } from '../components';
import { Window } from '../layouts';

type Data = {
  reaction_gas: string;
  ion_agent_gas: string;
  efficiency: number;
  ratio: number;
  ionizer_gases: IonizerGas[];
};

type IonizerGas = {
  gas: string;
  ion_agents: string[];
};

export const Ionizer = (props) => {
  const { act, data } = useBackend<Data>();
  const { reaction_gas, ion_agent_gas, efficiency, ratio, ionizer_gases } =
    data;

  const reaction_list: string[] = [];
  const ionizer_list: string[] = [];

  const [chosen_reaction, set_chosen_reaction] = useState(reaction_gas);
  const [chosen_ion_agent, set_chosen_ion_agent] = useState(ion_agent_gas);

  ionizer_gases.forEach((index: IonizerGas) => { reaction_list.push(index.gas); index.ion_agents.forEach((ion_agent: string) => { ionizer_list.includes(ion_agent) || ionizer_list.push(ion_agent); }); });

  return (
    <Window width={480} height={500}>
      <Window.Content>
        <Section title="Ionizer" fill={1} overflow-y="scroll">
          {efficiency}
          <br />
          {reaction_gas}
          <br />
          {ion_agent_gas}
          <Flex direction="row">
            <Flex direction="column">
              Reaction Gas
            {reaction_list.map((gas: string) => (
              <Flex.Item key={gas} p={1}>
                <Button content={gas} selected={gas === chosen_reaction} width="100px" onClick={() => { chosen_reaction ? set_chosen_reaction(null) : set_chosen_reaction(gas); set_chosen_ion_agent(null); }} disabled={chosen_reaction && chosen_reaction !== gas} />
              </Flex.Item>
            ))}
            </Flex>
            <Flex direction="column">
              Ionizer Gas
            {ionizer_list.map((gas: string) => (
              <Flex.Item key={gas} p={1}>
                <Button content={gas} selected={gas === chosen_ion_agent} width="100px" onClick={() => { chosen_ion_agent ? set_chosen_ion_agent(null) : set_chosen_ion_agent(gas); }} disabled={chosen_ion_agent ? chosen_ion_agent !== gas : !ionizer_gases.find((value) => { return value.gas === chosen_reaction; })?.ion_agents?.find((value) => { return value === gas; })} />
              </Flex.Item>
            ))}
            </Flex>
          </Flex>
          <Button content="Set Mix" onClick={() => { act("switch_mix", { reactor: chosen_reaction, ion_agent: chosen_ion_agent }); }} disabled={!(chosen_reaction && chosen_ion_agent)} />
          <Knob
            size={1.25}
            color={'yellow'}
            value={ratio}
            unit=""
            format={(i) => {
              return i.toFixed(1);
            }}
            minValue={0.1}
            maxValue={1}
            step={0.1}
            stepPixelSize={5}
            onDrag={(e, value) =>
              act('change_ratio', {
                ratio: value,
              })
            }
          />
        </Section>
      </Window.Content>
    </Window>
  );
};
