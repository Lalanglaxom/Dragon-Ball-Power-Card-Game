extends Node

signal card_hover(Card2D)
signal card_unhover(Card2D)
signal card_chosen()
signal card_returned(Card2D)
signal return_chosen(Card2D)
signal faux_chosen

signal card2d_button_needed
signal card2d_button_unneeded
signal card3d_button_needed
signal card3d_button_unneeded

signal card_3d_hover(Card3D)
signal card_3d_unhover(Card3D)
signal card_3d_flip(Card3D)


# Pile Signal
signal draw_pile_updated
signal on_draw_pressed(amount: int)
signal card_drew(Card2D)


# Game Signal
signal finished_set_turn
signal end_turn_pressed
signal game_round_end
