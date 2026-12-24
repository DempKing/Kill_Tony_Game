import type { GuestDef } from '../game/types';

/** Guests and bucket comics are invented. */
export const GUESTS: GuestDef[] = [
  { id: 'marlene', name: 'Marlene Voss', line: '40 years on the road. Owns two casinos\' worth of sequins.', loves: 'honest',
    good: ["\"Honey, I'd have given up smoking for a minute like that.\"", "\"You didn't rush. Nobody your age doesn't rush.\""],
    bad: ["\"I've had two husbands with better timing. Both dead.\"", "\"Sweetheart. Drink some water.\""] },
  { id: 'dooley', name: 'Big Dooley', line: 'Ex-wrestler. Cries at commercials.', loves: 'joke',
    good: ["\"I hit the desk so hard I hurt my good hand!\"", "\"That's going in my group chat.\""],
    bad: ["\"I once lost to a folding chair, and I felt better than that.\"", "\"I wanna hug you. Not in a good way.\""] },
  { id: 'priya', name: 'Priya Raman', line: 'Three specials. Zero patience.', loves: 'roast',
    good: ["\"Fine. FINE. That was good. Don't make it weird.\"", "\"I'm stealing your pause. Not the joke. The pause.\""],
    bad: ["\"I started a shopping list during the second one.\"", "\"You apologized with your shoulders the whole time.\""] },
  { id: 'cass', name: 'Cass Delgado', line: 'Podcaster. Once talked for nine hours.', loves: 'honest',
    good: ["\"I need the whole story. Do you have six hours?\"", "\"That's a real person up there. I felt that.\""],
    bad: ["\"I like YOU. I don't know who wrote that.\"", "\"There was a truth in there. It got away.\""] },
  { id: 'skip', name: 'Skip Tremaine', line: 'Game show host. Teeth insured separately.', loves: 'joke',
    good: ["\"Ding ding ding! Tell them what they've won!\"", "\"I'd put that on at eight, seven Central.\""],
    bad: ["\"Ooh, I'm sorry. The correct answer was 'a punchline.'\"", "\"We'll be right back, whether you like it or not.\""] },
  { id: 'nadia', name: 'Nadia Frost', line: 'Roast writer. Banned from four weddings.', loves: 'roast',
    good: ["\"I had a whole page on you. You ruined it.\"", "\"Mean, short, done. Marry me.\""],
    bad: ["\"I can't make fun of that. It'd be a crime scene.\"", "\"I've written nicer things about landlords.\""] },
];

export interface BucketComic {
  name: string;
  line: string;
  /** 0 bombed, 1 fine, 2 killed. */
  result: 0 | 1 | 2;
  after: string;
}

export const BUCKET: BucketComic[] = [
  { name: 'Gary Plunkett', line: "So airplane food, right? ...I've never been on one.", result: 0, after: 'Tony asks him to define "airplane."' },
  { name: 'Lil Dentist', line: "I'm a real dentist. I also numb crowds for free.", result: 2, after: 'The desk makes him look at Redban\'s molars.' },
  { name: 'Wanda Pike', line: "I'm 71. My safe word is 'who's there?'", result: 2, after: 'Wanda gets a standing ovation and a joke book.' },
  { name: 'Tyler with a Y', line: "My girlfriend says I'm distant. She's in Tulsa.", result: 1, after: 'Good bones. Tony tells him to come back.' },
  { name: 'Moss', line: '(forty seconds of eye contact)', result: 1, after: 'Nobody can agree on what that was.' },
  { name: 'Denise from Payroll', line: "I know what everyone in this room makes. That's the joke.", result: 2, after: 'Two staff members leave the building.' },
  { name: 'DJ Regret', line: "Who here's divorced? ...Cool. Me too. That's my time.", result: 0, after: 'It was not his time. He had fifty seconds.' },
  { name: 'Coach Rick', line: "I coach eighth-grade girls' volleyball. We're all scared.", result: 2, after: 'Tony makes him give the band a halftime speech.' },
  { name: 'Percival', line: 'I do impressions. This is my father, leaving.', result: 1, after: 'He walks off. He does not come back.' },
  { name: 'Two-Time Tina', line: "I've been struck by lightning twice. The second time was an encore.", result: 2, after: 'She shows the panel the scar. It\'s shaped like Ohio.' },
  { name: 'Brayden', line: "Wife bad. ...I'm nineteen.", result: 0, after: 'The bear came early. Nobody blamed the bear.' },
  { name: 'Officer Phil', line: "I'm off duty, so laugh at your own risk.", result: 1, after: 'Three people in row two slide down in their seats.' },
];

export const HEADLINES = {
  bad: ['Local comic survives', 'Silence, reviewed', 'A minute happened'],
  ok: ['Solid minute, good hang', 'The room came around', 'They remembered the name'],
  great: ['Destroyed', 'The desk needed a minute', 'Nobody wants to follow that'],
};
